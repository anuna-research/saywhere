use saywhere::{Wordlist, decode_hierarchical, encode_hierarchical};

fn main() {
    let manifest_dir = env!("CARGO_MANIFEST_DIR");
    let wl = Wordlist::load(format!("{manifest_dir}/data/bip39-english.json")).unwrap();

    let locations: Vec<(&str, f64, f64)> = vec![
        ("nyc", 40.7128, -74.0060),
        ("tokyo", 35.6762, 139.6503),
        ("london", 51.5074, -0.1278),
        ("sydney", -33.8688, 151.2093),
        ("paris", 48.8566, 2.3522),
        ("rio", -22.9068, -43.1729),
        ("mumbai", 19.0760, 72.8777),
        ("dubai", 25.2048, 55.2708),
        ("moscow", 55.7558, 37.6173),
        ("beijing", 39.9042, 116.4074),
        ("null_island", 0.0, 0.0),
        ("north_pole", 90.0, 0.0),
        ("south_pole", -90.0, 0.0),
        ("date_line", 0.0, 180.0),
        ("antimeridian", 0.0, -180.0),
        ("eiffel", 48.8584, 2.2945),
        ("liberty", 40.6892, -74.0445),
        ("pyramid", 29.9792, 31.1342),
        ("machu_picchu", -13.1631, -72.5450),
        ("opera_house", -33.8568, 151.2153),
        ("taj_mahal", 27.1751, 78.0421),
        ("death_valley", 36.5323, -116.9325),
        ("everest", 28.0026, 86.8528),
        ("mariana", 11.3733, 142.5917),
    ];

    for (name, lat, lon) in &locations {
        let phrases = encode_hierarchical(*lat, *lon, 5, &wl).unwrap();
        for (i, phrase) in phrases.iter().enumerate() {
            let precision = i + 1;
            let result = decode_hierarchical(phrase, &wl).unwrap();
            let c = result.coordinates;
            let b = result.bounds;
            println!(
                "{name}|{precision}|{phrase}|{lat}|{lon}|{lat_min}|{lat_max}|{lon_min}|{lon_max}",
                lat = c.latitude,
                lon = c.longitude,
                lat_min = b.lat_min,
                lat_max = b.lat_max,
                lon_min = b.lon_min,
                lon_max = b.lon_max,
            );
        }
    }
}
