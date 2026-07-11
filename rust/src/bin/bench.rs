use saywhere::{Wordlist, decode_hierarchical, encode_hierarchical, encode_with_checksum};
use std::time::Instant;

fn main() {
    let manifest_dir = env!("CARGO_MANIFEST_DIR");
    let wl = Wordlist::load(format!("{manifest_dir}/data/bip39-english.json")).unwrap();

    let locations: Vec<(f64, f64)> = vec![
        (40.7128, -74.0060),
        (35.6762, 139.6503),
        (51.5074, -0.1278),
        (-33.8688, 151.2093),
        (48.8566, 2.3522),
        (-22.9068, -43.1729),
        (19.0760, 72.8777),
        (25.2048, 55.2708),
        (55.7558, 37.6173),
        (39.9042, 116.4074),
        (0.0, 0.0),
        (90.0, 0.0),
        (-90.0, 0.0),
        (0.0, 180.0),
        (0.0, -180.0),
        (48.8584, 2.2945),
        (40.6892, -74.0445),
        (29.9792, 31.1342),
        (-13.1631, -72.5450),
        (-33.8568, 151.2153),
    ];

    let iterations = 100_000;

    // Warmup
    for (lat, lon) in &locations {
        let _ = encode_hierarchical(*lat, *lon, 3, &wl);
    }

    // Benchmark encode (precision 3)
    let start = Instant::now();
    for _ in 0..iterations {
        for (lat, lon) in &locations {
            let _ = encode_hierarchical(*lat, *lon, 3, &wl).unwrap();
        }
    }
    let elapsed = start.elapsed();
    let total_ops = iterations * locations.len();
    let ns_per_op = elapsed.as_nanos() as f64 / total_ops as f64;
    println!("encode_hierarchical (precision 3): {:.0} ns/op ({:.0} ops/sec, {} total)", ns_per_op, 1e9 / ns_per_op, total_ops);

    // Benchmark encode with checksum
    let start = Instant::now();
    for _ in 0..iterations {
        for (lat, lon) in &locations {
            let _ = encode_with_checksum(*lat, *lon, 3, &wl).unwrap();
        }
    }
    let elapsed = start.elapsed();
    let ns_per_op = elapsed.as_nanos() as f64 / total_ops as f64;
    println!("encode_with_checksum (precision 3): {:.0} ns/op ({:.0} ops/sec, {} total)", ns_per_op, 1e9 / ns_per_op, total_ops);

    // Collect phrases for decode benchmark
    let phrases: Vec<String> = locations.iter()
        .map(|(lat, lon)| {
            let p = encode_hierarchical(*lat, *lon, 3, &wl).unwrap();
            p[2].clone()
        })
        .collect();

    let checksummed: Vec<String> = locations.iter()
        .map(|(lat, lon)| encode_with_checksum(*lat, *lon, 3, &wl).unwrap())
        .collect();

    // Benchmark decode (no checksum)
    let start = Instant::now();
    for _ in 0..iterations {
        for phrase in &phrases {
            let _ = decode_hierarchical(phrase, &wl).unwrap();
        }
    }
    let elapsed = start.elapsed();
    let ns_per_op = elapsed.as_nanos() as f64 / total_ops as f64;
    println!("decode_hierarchical (3 words):     {:.0} ns/op ({:.0} ops/sec, {} total)", ns_per_op, 1e9 / ns_per_op, total_ops);

    // Benchmark decode (with checksum)
    let start = Instant::now();
    for _ in 0..iterations {
        for phrase in &checksummed {
            let _ = decode_hierarchical(phrase, &wl).unwrap();
        }
    }
    let elapsed = start.elapsed();
    let ns_per_op = elapsed.as_nanos() as f64 / total_ops as f64;
    println!("decode_hierarchical (3+checksum):  {:.0} ns/op ({:.0} ops/sec, {} total)", ns_per_op, 1e9 / ns_per_op, total_ops);

    // Benchmark encode precision 5
    let start = Instant::now();
    for _ in 0..iterations {
        for (lat, lon) in &locations {
            let _ = encode_hierarchical(*lat, *lon, 5, &wl).unwrap();
        }
    }
    let elapsed = start.elapsed();
    let ns_per_op = elapsed.as_nanos() as f64 / total_ops as f64;
    println!("encode_hierarchical (precision 5): {:.0} ns/op ({:.0} ops/sec, {} total)", ns_per_op, 1e9 / ns_per_op, total_ops);

    // Benchmark wordlist load
    let wl_path = format!("{manifest_dir}/data/bip39-english.json");
    let wl_iterations = 1_000;
    let start = Instant::now();
    for _ in 0..wl_iterations {
        let _ = Wordlist::load(&wl_path).unwrap();
    }
    let elapsed = start.elapsed();
    let ns_per_op = elapsed.as_nanos() as f64 / wl_iterations as f64;
    println!("wordlist_load:                     {:.0} ns/op ({:.0} ops/sec, {} total)", ns_per_op, 1e9 / ns_per_op, wl_iterations);
}
