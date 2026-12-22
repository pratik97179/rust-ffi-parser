//! The flat buffer that carries a decoded document from Rust to Dart.
//!
//! Values are written in document order. Each starts with a one-byte tag, and
//! every number is little-endian:
//!
//! | Tag | Value | Bytes after the tag |
//! |---|---|---|
//! | 0 | null | none |
//! | 1 | false | none |
//! | 2 | true | none |
//! | 3 | integer | `i64` |
//! | 4 | double | `f64` |
//! | 5 | string | `u32` byte length, then UTF-8 |
//! | 6 | array | `u32` count, then the values |
//! | 7 | object | `u32` count, then a key and a value for each field |
//!
//! A key is written like a string without its tag. The reader is
//! `lib/native/result_reader.dart`, and both files must change together.

use serde_json::{Number, Value};

/// Appends `value` to `out`.
///
/// The parsed text must be shorter than 4 GiB. No length or count can exceed
/// the size of the text, so all of them then fit in a `u32`.
pub fn encode(value: &Value, out: &mut Vec<u8>) {
    match value {
        Value::Null => out.push(0),
        Value::Bool(false) => out.push(1),
        Value::Bool(true) => out.push(2),
        Value::Number(number) => encode_number(number, out),
        Value::String(text) => {
            out.push(5);
            encode_text(text, out);
        }
        Value::Array(items) => {
            out.push(6);
            encode_size(items.len(), out);
            for item in items {
                encode(item, out);
            }
        }
        Value::Object(fields) => {
            out.push(7);
            encode_size(fields.len(), out);
            for (key, value) in fields {
                encode_text(key, out);
                encode(value, out);
            }
        }
    }
}

/// Integers outside the signed 64-bit range become doubles, as in Dart.
fn encode_number(number: &Number, out: &mut Vec<u8>) {
    if let Some(integer) = number.as_i64() {
        out.push(3);
        out.extend_from_slice(&integer.to_le_bytes());
    } else {
        let double = number.as_f64().expect("every JSON number has an f64 value");
        out.push(4);
        out.extend_from_slice(&double.to_le_bytes());
    }
}

fn encode_text(text: &str, out: &mut Vec<u8>) {
    encode_size(text.len(), out);
    out.extend_from_slice(text.as_bytes());
}

fn encode_size(size: usize, out: &mut Vec<u8>) {
    out.extend_from_slice(&(size as u32).to_le_bytes());
}
