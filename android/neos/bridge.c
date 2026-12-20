#include <jni.h>
#include "_cgo_export.h"
#define API(name) Java_com_example_test_1fresh_1project_NeosVpnService_##name
JNIEXPORT jint JNICALL API(startNative)(JNIEnv *e,jobject self,jint fd,jstring cfg) {
 const char *s=(*e)->GetStringUTFChars(e,cfg,0);
 if(!s)return -1;
 int rc=neosOpen(fd,(char*)s);
 (*e)->ReleaseStringUTFChars(e,cfg,s);
 return rc;
}
JNIEXPORT jint JNICALL API(setEndpoint)(JNIEnv *e,jobject self,jstring addr,jint keep) {
 const char *s=(*e)->GetStringUTFChars(e,addr,0);
 if(!s)return -1;
 int rc=neosEndpoint((char*)s,keep);
 (*e)->ReleaseStringUTFChars(e,addr,s);
 return rc;
}
JNIEXPORT jint JNICALL API(socketNative)(JNIEnv *e,jobject self,jint family){return neosSocket(family);}
JNIEXPORT jlong JNICALL API(handshake)(JNIEnv *e,jobject self){return neosReply();}
JNIEXPORT void JNICALL API(stopNative)(JNIEnv *e,jobject self){neosClose();}
