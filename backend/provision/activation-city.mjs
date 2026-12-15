import fs from 'node:fs';
import {Reader} from 'mmdb-lib';

// DB-IP City Lite / CC BY 4.0, https://db-ip.com/db/download/ip-to-city-lite
// Only the country and city at activation are retained. The source IP and
// coordinates are never persisted or submitted to a geolocation service.
const path = process.env.NEOS_CITY_DB || '/app/data/dbip-city-lite.mmdb';
const regions = new Intl.DisplayNames(['ru'], {type:'region'});
let reader;
if (fs.existsSync(path)) {
  try {
    reader = new Reader(fs.readFileSync(path));
  } catch {
    console.warn('City database unavailable. QR registration is still enabled.');
  }
}
export function lookupCity(address) {
  try {
    if (!reader || typeof address !== 'string') return {};
    const row = reader.get(address.replace(/^::ffff:/i, ''));
    if (!row) return {};
    const code = row.country?.iso_code;
    const country = row.country?.names?.ru ||
      (/^[A-Z]{2}$/.test(code) ? regions.of(code) : row.country?.names?.en);
    const city = row.city?.names?.ru || row.city?.names?.en;
    return {country,city};
  } catch {
    return {};
  }
}
