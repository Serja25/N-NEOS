package com.example.test_fresh_project

import android.app.*
import android.content.*
import android.net.VpnService
import android.os.*
import android.util.Base64
import io.flutter.plugin.common.MethodChannel
import java.net.InetAddress
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

class NeosVpnService : VpnService() {
    private external fun startNative(fd: Int, config: String): Int
    private external fun setEndpoint(addr: String, keep: Int): Int
    private external fun socketNative(family: Int): Int
    private external fun handshake(): Long
    private external fun stopNative()
    companion object {
        private val main = Handler(Looper.getMainLooper())
        private val worker = Executors.newSingleThreadScheduledExecutor()
        private var pending: Map<*, *>? = null
        private var reply: MethodChannel.Result? = null
        @Volatile private var generation = 0
        @Volatile private var instance: NeosVpnService? = null
        @Volatile var state = "down"
            private set
        fun start(context: Context, data: Map<*, *>, result: MethodChannel.Result) {
            if (state != "down" || prepare(context) != null) {
                result.success(false)
                return
            }
            generation++
            val token = generation
            state = "connecting"
            pending = data
            reply = result
            try {
                val intent = Intent(context, NeosVpnService::class.java).putExtra("id", token)
                if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(intent)
                else context.startService(intent)
                main.postDelayed({ if (token == generation && reply != null) stop() }, 30000)
            } catch (_: Exception) { stop() }
        }
        fun stop() {
            generation++
            pending = null
            reply?.success(false)
            reply = null
            state = "down"
            val service = instance ?: return
            instance = null
            worker.execute { service.closeEngine() }
            service.stopForeground(STOP_FOREGROUND_REMOVE)
            service.stopSelf()
        }
    }

    private var opened = false
    private var descriptor: ParcelFileDescriptor? = null
    private fun closeEngine() {
        if (opened) stopNative()
        opened = false
        descriptor?.close()
        descriptor = null
    }
    private fun notifyRunning() {
        val id = "neos.vpn"
        val nm = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26)
            nm.createNotificationChannel(NotificationChannel(id,"VPN",NotificationManager.IMPORTANCE_LOW))
        val launch = PendingIntent.getActivity(this,0,Intent(this,MainActivity::class.java),PendingIntent.FLAG_IMMUTABLE)
        val n = androidx.core.app.NotificationCompat.Builder(this,id)
            .setSmallIcon(applicationInfo.icon).setContentTitle("НЕОСЬ VPN")
            .setContentIntent(launch).setOngoing(true).build()
        startForeground(20,n)
    }
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val token = intent?.getIntExtra("id",-1) ?: -1
        val data = pending
        if (token != generation || data == null) {
            if (instance == null) stopSelfResult(startId)
            return START_NOT_STICKY
        }
        pending = null
        instance = this
        try {
            notifyRunning()
            worker.execute {
                if (generation != token) return@execute
                try {
                    System.loadLibrary("neos")
                    val direct = data["directRU"] == true
                    if (data["neosAwg"] == null) {
                        open(data)
                        report(token,"wg")
                        return@execute
                    }
                    val awg = (data["neosAwg"] as Map<*, *>).toMutableMap().apply { put("directRU",direct) }
                    val auto = data["neosMode"] == "auto"
                    if (auto) {
                        try { open(data) } catch (_: Exception) {
                            closeEngine()
                            if (generation != token) return@execute
                            open(awg)
                            report(token,"awg")
                            return@execute
                        }
                        report(token,"wg")
                        monitor(token,awg)
                    } else {
                        open(awg)
                        report(token,"awg")
                    }
                } catch (_: Exception) { fail(token) }
                  catch (_: LinkageError) { fail(token) }
            }
        } catch (_: Exception) { stop() }
        return START_NOT_STICKY
    }
    private fun fail(token: Int) { main.post { if (token == generation) stop() } }
    private fun report(token: Int, protocol: String) {
        main.post {
            if (generation == token) {
                state = "up:" + protocol
                reply?.success(true)
                reply = null
            }
        }
    }
    private fun monitor(token: Int, awg: Map<*, *>) {
        worker.schedule({
            if (token == generation && opened) {
                val last = handshake()
                if (last > 0 && System.currentTimeMillis()/1000 - last < 180) {
                    monitor(token,awg)
                } else {
                    try {
                        open(awg)
                        report(token,"awg")
                    } catch (_: Exception) { fail(token) }
                }
            }
        }, 12, TimeUnit.SECONDS)
    }
    private fun key(value: Any?): String {
        val bytes = Base64.decode(value as String, Base64.NO_WRAP)
        require(bytes.size == 32)
        return bytes.joinToString("") { "%02x".format(it.toInt() and 255) }
    }
    private fun open(cfg: Map<*, *>) {
        val endpoint = cfg["endpoint"] as String
        val ip = InetAddress.getByName(endpoint.substringBeforeLast(':').removeSurrounding("[","]"))
        val port = endpoint.substringAfterLast(':').toInt()
        require(port in 1..65535)
        val remote = if (ip.address.size == 4) "${ip.hostAddress}:$port" else "[${ip.hostAddress}]:$port"
        val builder = Builder().setSession("НЕОСЬ").setMtu((cfg["mtu"] as? Int) ?: 1280)
        if (Build.VERSION.SDK_INT >= 29) builder.setMetered(false)
        for (addr in cfg["address"] as List<*>) {
            val a = addr as String
            builder.addAddress(a.substringBefore('/'),a.substringAfter('/').toInt())
        }
        for (dns in cfg["dns"] as? List<*> ?: emptyList<String>()) builder.addDnsServer(dns as String)
        val settings = buildString {
            appendLine("private_key=" + key(cfg["privateKey"]))
            (cfg["parameters"] as? Map<*, *>)?.forEach { (k,v) ->
                require(k.toString().matches(Regex("[a-z0-9_]+")) && !v.toString().contains('\n'))
                appendLine("$k=$v")
            }
            appendLine("replace_peers=true")
            appendLine("public_key=" + key(cfg["serverPublicKey"]))
            cfg["presharedKey"]?.let { appendLine("preshared_key=" + key(it)) }
            for (route in cfg["allowedIps"] as List<*>) {
                val r = route as String
                builder.addRoute(r.substringBefore('/'),r.substringAfter('/').toInt())
                appendLine("allowed_ip=$r")
            }
        }
        if (cfg["directRU"] == true) {
            check(Build.VERSION.SDK_INT >= 33)
            assets.open("ru-routes.txt").bufferedReader().useLines { lines ->
                lines.forEach { route ->
                    val ipAddress = InetAddress.getByName(route.substringBefore('/'))
                    builder.excludeRoute(android.net.IpPrefix(ipAddress,route.substringAfter('/').toInt()))
                }
            }
        }
        val next = checkNotNull(builder.establish())
        closeEngine()
        descriptor = next
        check(startNative(next.fd,settings)==0)
        opened = true
        for (family in 0..1) {
            val socket = socketNative(family)
            if (socket >= 0) check(protect(socket))
            else check(family != (if (ip.address.size == 4) 0 else 1))
        }
        check(setEndpoint(remote,(cfg["keepalive"] as? Int) ?: 25)==0)
    }
    override fun onRevoke() { main.post { if(instance === this) stop() } }
    override fun onDestroy() {
        if (instance === this) stop()
        super.onDestroy()
    }
}
