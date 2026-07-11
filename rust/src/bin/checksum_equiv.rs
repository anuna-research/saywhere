use saywhere::checksum::{compute_terminal_checksum_crc8, compute_terminal_checksum_simple};
use saywhere::{Wordlist, encode_hierarchical};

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
    ];

    for (name, lat, lon) in &locations {
        let phrases = encode_hierarchical(*lat, *lon, 3, &wl).unwrap();
        let phrase3 = &phrases[2];
        let words: Vec<&str> = phrase3.split('.').collect();
        let crc8_idx = compute_terminal_checksum_crc8(&words, &wl).unwrap();
        let simple_idx = compute_terminal_checksum_simple(&words);
        println!("{name}|{phrase3}|{crc8_idx}|{simple_idx}");
    }
}
