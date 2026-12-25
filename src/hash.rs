//! SHA-256 (Windows' BCrypt), used to check that an installed file is the one written.
use windows::Win32::Security::Cryptography::*;

pub fn sha256(data: &[u8]) -> Result<[u8; 32], String> {
    let mut hash = [0u8; 32];
    let st = unsafe { BCryptHash(BCRYPT_SHA256_ALG_HANDLE, None, data, &mut hash) };
    if st.is_err() {
        return Err("SHA-256 failed".into());
    }
    Ok(hash)
}

pub fn sha256_hex(data: &[u8]) -> Result<String, String> {
    Ok(sha256(data)?.iter().map(|b| format!("{b:02x}")).collect())
}

#[cfg(test)]
mod tests {
	use super::*;

	#[test]
	fn sha256_known_value() {
		assert_eq!(sha256_hex(b"abc").unwrap(), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
	}
}
