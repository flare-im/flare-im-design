#!/usr/bin/env python3
"""Deterministic generator for the unified Flare IM message notification tone.

Outputs in the script's directory (or --out-dir):
  - flare_message_tone.wav : PCM 16-bit LE, 44.1 kHz, mono (source of truth)
  - flare_message_tone.caf : Apple CAF container with lpcm 16-bit LE (iOS)
  - flare_message_tone.mp3 : MP3 128 kbps CBR via libmp3lame (Web/Tauri/fallback)
  - flare_message_tone.ogg : Ogg Vorbis via libvorbis (Android res/raw & Web)

Transcoding backend priority:
  1. ffmpeg (libmp3lame / libvorbis / caf) when available on PATH
  2. gst-launch-1.0 (lamemp3enc / vorbisenc + oggmux) for mp3/ogg, and
     pure-Python CAF writer (big-endian header + desc/data chunks,
     mFormatFlags=2 for pcm_s16le) when ffmpeg is unavailable or lacks caf.

Usage:
  python3 generate-tone.py
  python3 generate-tone.py --verify
"""

from __future__ import annotations

import argparse
import hashlib
import math
import shutil
import struct
import subprocess
import sys
import wave
from pathlib import Path
from typing import Sequence

# ---------------------------------------------------------------------------
# Acoustic & format parameters (fixed constants for 100% deterministic output)
# ---------------------------------------------------------------------------
SAMPLE_RATE = 44100          # 44.1 kHz (cross-platform standard; iOS/Android/Web)
CHANNELS = 1                 # Mono (compact, avoids stereo phase issues on mobile)
SAMPLE_WIDTH = 2             # 16-bit signed linear PCM (pcm_s16le)
DURATION_SEC = 0.320         # 320 ms (within 280-350 ms target)
NUM_SAMPLES = int(round(SAMPLE_RATE * DURATION_SEC))  # 14112 samples

# Target peak level: -6.5 dBFS (comfortably within -6 dBFS, crisp without harshness)
TARGET_PEAK_DBFS = -6.5
TARGET_PEAK_LINEAR = 10.0 ** (TARGET_PEAK_DBFS / 20.0)

# Two-note ascending perfect fourth chime: G5 (783.99 Hz) -> C6 (1046.50 Hz)
# Each note: (onset_sec, freq_hz, attack_sec, note_weight, harmonics[(mult, amp, tau_sec)])
NOTES = (
    (
        0.004,               # 4 ms clean lead-in -> <1% amplitude in first 5 ms
        783.9908719634985,   # G5
        0.010,               # 10 ms C2-smooth fade-in
        0.78,                # Slightly softer upbeat first note
        (
            (1.0, 1.00, 0.056),  # Fundamental
            (2.0, 0.20, 0.032),  # Gentle 2nd harmonic warmth
            (3.0, 0.05, 0.018),  # Subtle crispness
        ),
    ),
    (
        0.098,               # 98 ms onset (gentle overlap with G5 tail)
        1046.5022612023945,  # C6 (ascending perfect 4th)
        0.010,               # 10 ms C2-smooth fade-in
        1.00,                # Affirmative second chime
        (
            (1.0, 1.00, 0.060),  # Fundamental
            (2.0, 0.18, 0.034),  # Gentle 2nd harmonic
            (3.0, 0.04, 0.018),  # Subtle shimmer
        ),
    ),
)

# Smooth master tail fade-out (ensures exact 0 at tail & <1% in last 5 ms)
FADE_OUT_START_SEC = 0.265
FADE_OUT_END_SEC = 0.316     # 4 ms clean zero tail (316-320 ms)

# Deterministic Ogg bitstream serial number ("FLAR")
OGG_FIXED_SERIAL = 0x464C4152

# Encoding parameters
MP3_BITRATE_KBPS = 128
VORBIS_QUALITY = 0.5         # ~160 kbps nominal for music, ~4-6 KB for 320 ms mono


def smootherstep(u: float) -> float:
    """C2-continuous quintic Hermite step on [0, 1] (zero 1st & 2nd derivatives at ends)."""
    if u <= 0.0:
        return 0.0
    if u >= 1.0:
        return 1.0
    return u * u * u * (10.0 + u * (-15.0 + 6.0 * u))


def synthesize_pcm_samples() -> list[int]:
    """Synthesize deterministic 16-bit signed mono PCM samples."""
    raw = [0.0] * NUM_SAMPLES
    active_window = [0.0] * NUM_SAMPLES

    for i in range(NUM_SAMPLES):
        t = i / SAMPLE_RATE
        sample = 0.0

        for onset, freq, attack, weight, harmonics in NOTES:
            if t < onset:
                continue
            dt = t - onset
            env_in = smootherstep(dt / attack)
            note_val = 0.0
            for mult, h_amp, tau in harmonics:
                note_val += h_amp * math.exp(-dt / tau) * math.sin(2.0 * math.pi * (freq * mult) * dt)
            sample += weight * env_in * note_val

        # Master fade-out to zero before FADE_OUT_END_SEC
        if t >= FADE_OUT_END_SEC:
            fade_out = 0.0
        elif t > FADE_OUT_START_SEC:
            fade_out = 1.0 - smootherstep((t - FADE_OUT_START_SEC) / (FADE_OUT_END_SEC - FADE_OUT_START_SEC))
        else:
            fade_out = 1.0

        # Active mask for DC offset removal (strictly 0 outside active sound)
        if t <= NOTES[0][0] or t >= FADE_OUT_END_SEC:
            win = 0.0
        else:
            win_in = smootherstep((t - NOTES[0][0]) / NOTES[0][2])
            win = win_in * fade_out

        raw[i] = sample * fade_out
        active_window[i] = win

    # Remove any tiny residual DC offset without disturbing zero endpoints
    win_sum = sum(active_window)
    if win_sum > 0.0:
        dc_bias = sum(raw) / win_sum
        for i in range(NUM_SAMPLES):
            raw[i] -= dc_bias * active_window[i]

    # Peak-normalize to TARGET_PEAK_LINEAR (-6.5 dBFS)
    peak = max(abs(x) for x in raw)
    if peak <= 0.0:
        raise RuntimeError("Synthesized waveform is silent")
    scale = (TARGET_PEAK_LINEAR * 32767.0) / peak

    pcm: list[int] = []
    for x in raw:
        val = int(round(x * scale))
        if val > 32767:
            val = 32767
        elif val < -32768:
            val = -32768
        pcm.append(val)

    # Guarantee exact zero first/last samples
    pcm[0] = 0
    pcm[-1] = 0
    return pcm


def write_wav(path: Path, pcm: Sequence[int]) -> None:
    """Write standard PCM 16-bit LE 44.1 kHz mono WAV file."""
    pcm_bytes = struct.pack(f"<{len(pcm)}h", *pcm)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(CHANNELS)
        wf.setsampwidth(SAMPLE_WIDTH)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(pcm_bytes)


def write_caf_python(path: Path, pcm: Sequence[int]) -> None:
    """Write Apple Core Audio Format (CAF v1) with lpcm 16-bit LE (pcm_s16le).

    CAF specification (all header/chunk metadata is big-endian):
      - File header (8 bytes): 'caff', version=1 (u16), flags=0 (u16)
      - 'desc' chunk (12 + 32 bytes):
          mSampleRate       = 44100.0 (float64 BE)
          mFormatID         = 'lpcm'  (4cc)
          mFormatFlags      = 2       (kCAFLinearPCMFormatFlagIsLittleEndian)
          mBytesPerPacket   = 2       (1 ch * 2 bytes)
          mFramesPerPacket  = 1
          mChannelsPerFrame = 1
          mBitsPerChannel   = 16
      - 'data' chunk (12 + 4 + N*2 bytes):
          mEditCount        = 0       (u32 BE)
          mData             = raw pcm_s16le bytes
    """
    pcm_bytes = struct.pack(f"<{len(pcm)}h", *pcm)

    # CAFFileHeader: 4s H H (big-endian)
    file_header = struct.pack(">4sHH", b"caff", 1, 0)

    # Audio Description chunk ('desc'): 32-byte CAFAudioFormat payload
    k_caf_lpcm_little_endian = 1 << 1  # 2 (signed integer is default in CAF lpcm)
    bytes_per_frame = CHANNELS * SAMPLE_WIDTH
    desc_payload = struct.pack(
        ">d4sIIIII",
        float(SAMPLE_RATE),
        b"lpcm",
        k_caf_lpcm_little_endian,
        bytes_per_frame,  # mBytesPerPacket
        1,                # mFramesPerPacket
        CHANNELS,         # mChannelsPerFrame
        SAMPLE_WIDTH * 8, # mBitsPerChannel
    )
    desc_chunk = struct.pack(">4sq", b"desc", len(desc_payload)) + desc_payload

    # Audio Data chunk ('data'): 4-byte mEditCount + PCM payload
    data_payload_size = 4 + len(pcm_bytes)
    data_chunk = struct.pack(">4sqI", b"data", data_payload_size, 0) + pcm_bytes

    path.write_bytes(file_header + desc_chunk + data_chunk)


def _ogg_crc32(data: bytes) -> int:
    """Compute Ogg CRC-32 (RFC 3533, poly 0x04c11db7, MSB-first, init 0, no final xor)."""
    crc = 0
    for b in data:
        crc ^= b << 24
        for _ in range(8):
            if crc & 0x80000000:
                crc = ((crc << 1) ^ 0x04C11DB7) & 0xFFFFFFFF
            else:
                crc = (crc << 1) & 0xFFFFFFFF
    return crc


def normalize_ogg_serial(path: Path, serial: int = OGG_FIXED_SERIAL) -> None:
    """Rewrite Ogg bitstream serial number to a fixed constant and update page CRCs.

    Makes GStreamer oggmux output 100% deterministic across runs while preserving
    exact audio packets and RFC 3533 checksums.
    """
    raw = bytearray(path.read_bytes())
    pos = 0
    length = len(raw)
    pages = 0

    while pos < length:
        if raw[pos : pos + 4] != b"OggS":
            raise ValueError(f"Invalid Ogg page magic at offset {pos}")
        n_segments = raw[pos + 26]
        seg_table = raw[pos + 27 : pos + 27 + n_segments]
        body_len = sum(seg_table)
        page_len = 27 + n_segments + body_len
        if pos + page_len > length:
            raise ValueError(f"Truncated Ogg page at offset {pos}")

        # Verify original CRC before patching
        orig_crc = struct.unpack_from("<I", raw, pos + 22)[0]
        raw[pos + 22 : pos + 26] = b"\x00\x00\x00\x00"
        check_crc = _ogg_crc32(bytes(raw[pos : pos + page_len]))
        if check_crc != orig_crc:
            raise ValueError(f"Original Ogg CRC mismatch on page {pages}: {check_crc:#x} != {orig_crc:#x}")

        # Set deterministic bitstream serial number & recompute CRC
        struct.pack_into("<I", raw, pos + 14, serial)
        new_crc = _ogg_crc32(bytes(raw[pos : pos + page_len]))
        struct.pack_into("<I", raw, pos + 22, new_crc)

        pos += page_len
        pages += 1

    if pages == 0:
        raise ValueError("No Ogg pages found")
    path.write_bytes(bytes(raw))


def _ffmpeg_supports_caf(ffmpeg_bin: str) -> bool:
    proc = subprocess.run(
        [ffmpeg_bin, "-hide_banner", "-muxers"],
        capture_output=True,
        text=True,
        check=False,
    )
    for line in proc.stdout.splitlines():
        parts = line.split()
        if len(parts) >= 2 and parts[1] == "caf" and "E" in parts[0]:
            return True
    return False


def encode_caf(wav_path: Path, caf_path: Path, pcm: Sequence[int], ffmpeg_bin: str | None) -> str:
    if ffmpeg_bin and _ffmpeg_supports_caf(ffmpeg_bin):
        subprocess.run(
            [
                ffmpeg_bin,
                "-hide_banner",
                "-loglevel",
                "error",
                "-y",
                "-i",
                str(wav_path),
                "-c:a",
                "pcm_s16le",
                "-f",
                "caf",
                str(caf_path),
            ],
            check=True,
        )
        return "ffmpeg (-f caf pcm_s16le)"

    write_caf_python(caf_path, pcm)
    return "python-native CAF v1 writer (desc/data big-endian header, lpcm mFormatFlags=2 pcm_s16le)"


def encode_mp3(wav_path: Path, mp3_path: Path, ffmpeg_bin: str | None, gst_bin: str | None) -> str | None:
    if ffmpeg_bin:
        subprocess.run(
            [
                ffmpeg_bin,
                "-hide_banner",
                "-loglevel",
                "error",
                "-y",
                "-i",
                str(wav_path),
                "-c:a",
                "libmp3lame",
                "-b:a",
                f"{MP3_BITRATE_KBPS}k",
                "-write_xing",
                "0",
                str(mp3_path),
            ],
            check=True,
        )
        return f"ffmpeg (libmp3lame {MP3_BITRATE_KBPS} kbps CBR)"

    if gst_bin:
        subprocess.run(
            [
                gst_bin,
                "-q",
                "filesrc",
                f"location={wav_path}",
                "!",
                "wavparse",
                "!",
                "audioconvert",
                "!",
                "lamemp3enc",
                "target=bitrate",
                f"bitrate={MP3_BITRATE_KBPS}",
                "cbr=true",
                "encoding-engine-quality=high",
                "!",
                "filesink",
                f"location={mp3_path}",
            ],
            check=True,
        )
        return f"gst-launch-1.0 (lamemp3enc/libmp3lame {MP3_BITRATE_KBPS} kbps CBR)"

    return None


def encode_ogg(wav_path: Path, ogg_path: Path, ffmpeg_bin: str | None, gst_bin: str | None) -> str | None:
    if ffmpeg_bin:
        subprocess.run(
            [
                ffmpeg_bin,
                "-hide_banner",
                "-loglevel",
                "error",
                "-y",
                "-i",
                str(wav_path),
                "-c:a",
                "libvorbis",
                "-q:a",
                "5",
                str(ogg_path),
            ],
            check=True,
        )
        normalize_ogg_serial(ogg_path)
        return "ffmpeg (libvorbis -q:a 5, deterministic Ogg serial)"

    if gst_bin:
        subprocess.run(
            [
                gst_bin,
                "-q",
                "filesrc",
                f"location={wav_path}",
                "!",
                "wavparse",
                "!",
                "audioconvert",
                "!",
                "vorbisenc",
                f"quality={VORBIS_QUALITY}",
                "!",
                "oggmux",
                "!",
                "filesink",
                f"location={ogg_path}",
            ],
            check=True,
        )
        normalize_ogg_serial(ogg_path)
        return f"gst-launch-1.0 (vorbisenc/libvorbis quality={VORBIS_QUALITY} + oggmux, deterministic Ogg serial)"

    return None


def verify_wav_and_caf(wav_path: Path, caf_path: Path) -> None:
    """Verify WAV waveform quality (peak, RMS, DC, endpoints, 5 ms edges, discontinuity) and CAF headers."""
    with wave.open(str(wav_path), "rb") as wf:
        ch = wf.getnchannels()
        sw = wf.getsampwidth()
        sr = wf.getframerate()
        nframes = wf.getnframes()
        raw = wf.readframes(nframes)

    samples = struct.unpack(f"<{nframes}h", raw)
    duration_ms = (nframes / sr) * 1000.0
    max_abs = max(abs(s) for s in samples)
    peak_dbfs = 20.0 * math.log10(max_abs / 32767.0)
    rms = math.sqrt(sum(s * s for s in samples) / nframes)
    rms_dbfs = 20.0 * math.log10(rms / 32767.0)
    mean_lsb = sum(samples) / nframes
    dc_pct = (abs(mean_lsb) / 32767.0) * 100.0

    edge_n = int(round(sr * 0.005))  # 5 ms = 221 samples
    head_5ms_max = max(abs(s) for s in samples[:edge_n])
    tail_5ms_max = max(abs(s) for s in samples[-edge_n:])
    head_5ms_pct = (head_5ms_max / 32767.0) * 100.0
    tail_5ms_pct = (tail_5ms_max / 32767.0) * 100.0

    # Max sample-to-sample jump (smoothness check)
    max_delta = max(abs(samples[i] - samples[i - 1]) for i in range(1, nframes))
    max_delta_pct = (max_delta / 32767.0) * 100.0
    # Max second-order difference (click/impulse detector)
    max_d2 = max(
        abs(samples[i + 1] - 2 * samples[i] + samples[i - 1]) for i in range(1, nframes - 1)
    )
    max_d2_pct = (max_d2 / 32767.0) * 100.0
    clipped = sum(1 for s in samples if s >= 32767 or s <= -32768)

    print("=== WAV Signal Verification ===")
    print(f"File          : {wav_path.name} ({wav_path.stat().st_size} bytes)")
    print(f"Format        : PCM {sw * 8}-bit LE, {sr} Hz, {ch} ch, {nframes} frames ({duration_ms:.2f} ms)")
    print(f"Peak          : {max_abs}/32767 ({peak_dbfs:.2f} dBFS)")
    print(f"RMS           : {rms:.2f}/32767 ({rms_dbfs:.2f} dBFS)")
    print(f"DC Offset     : {mean_lsb:+.4f} LSB ({dc_pct:.5f}% full scale)")
    print(f"First / Last  : {samples[0]} / {samples[-1]}")
    print(f"First 5 ms max: {head_5ms_max}/32767 ({head_5ms_pct:.4f}% full scale)")
    print(f"Last  5 ms max: {tail_5ms_max}/32767 ({tail_5ms_pct:.4f}% full scale)")
    print(f"Max |d1| jump : {max_delta}/32767 ({max_delta_pct:.3f}% full scale)")
    print(f"Max |d2| curv : {max_d2}/32767 ({max_d2_pct:.3f}% full scale)")
    print(f"Clipped count : {clipped}")

    assert ch == 1 and sw == 2 and sr == 44100, "Unexpected WAV format"
    assert 280.0 <= duration_ms <= 350.0, f"WAV duration out of range: {duration_ms}"
    assert peak_dbfs <= -6.0, f"Peak exceeds -6 dBFS: {peak_dbfs:.2f}"
    assert samples[0] == 0 and samples[-1] == 0, "Endpoints must be 0"
    assert head_5ms_pct < 1.0, f"First 5 ms amplitude >= 1%: {head_5ms_pct:.4f}%"
    assert tail_5ms_pct < 1.0, f"Last 5 ms amplitude >= 1%: {tail_5ms_pct:.4f}%"
    assert clipped == 0, "Clipping detected"
    assert dc_pct < 0.05, f"DC offset too large: {dc_pct:.4f}%"

    # Verify CAF container structure & byte-exact PCM match with WAV
    caf_bytes = caf_path.read_bytes()
    magic, version, flags = struct.unpack_from(">4sHH", caf_bytes, 0)
    assert magic == b"caff" and version == 1 and flags == 0, "Invalid CAF file header"

    pos = 8
    desc_info = None
    caf_pcm = None
    while pos < len(caf_bytes):
        ctype, csize = struct.unpack_from(">4sq", caf_bytes, pos)
        pos += 12
        payload = caf_bytes[pos : pos + csize]
        pos += csize
        if ctype == b"desc":
            desc_info = struct.unpack(">d4sIIIII", payload)
        elif ctype == b"data":
            edit_count = struct.unpack_from(">I", payload, 0)[0]
            assert edit_count == 0, f"Unexpected CAF edit_count: {edit_count}"
            caf_pcm = payload[4:]

    assert desc_info is not None and caf_pcm is not None, "Missing CAF desc or data chunk"
    c_sr, c_fmt, c_flags, c_bpp, c_fpp, c_ch, c_bits = desc_info
    assert c_sr == 44100.0 and c_fmt == b"lpcm" and c_flags == 2
    assert c_bpp == 2 and c_fpp == 1 and c_ch == 1 and c_bits == 16
    assert caf_pcm == raw, "CAF PCM payload differs from WAV PCM payload"

    print("\n=== CAF Container Verification ===")
    print(f"File          : {caf_path.name} ({caf_path.stat().st_size} bytes)")
    print(
        f"Header        : caff v{version} flags={flags} | desc: {c_fmt.decode()} "
        f"{int(c_sr)} Hz, {c_ch} ch, {c_bits}-bit, mFormatFlags={c_flags} (little-endian)"
    )
    print(f"Data payload  : {len(caf_pcm)} bytes ({len(caf_pcm) // 2} frames, {len(caf_pcm) / (2 * c_sr) * 1000:.2f} ms), byte-identical to WAV PCM")


def verify_mp3_and_ogg(mp3_path: Path, ogg_path: Path) -> None:
    """Verify MP3 frame headers and Ogg Vorbis page CRCs & identification header."""
    if mp3_path.exists():
        data = mp3_path.read_bytes()
        assert len(data) > 0, "Empty MP3 file"
        # Parse MPEG-1 Layer III frames
        pos = 0
        if data[:3] == b"ID3":
            size = (
                ((data[6] & 0x7F) << 21)
                | ((data[7] & 0x7F) << 14)
                | ((data[8] & 0x7F) << 7)
                | (data[9] & 0x7F)
            )
            pos = 10 + size
        bitrates_v1_l3 = (0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0)
        sr_v1 = (44100, 48000, 32000, 0)
        frames = 0
        first_meta = None
        while pos + 4 <= len(data):
            hdr = struct.unpack_from(">I", data, pos)[0]
            if (hdr & 0xFFE00000) != 0xFFE00000:
                break
            ver = (hdr >> 19) & 3
            layer = (hdr >> 17) & 3
            br_idx = (hdr >> 12) & 0xF
            sr_idx = (hdr >> 10) & 3
            pad = (hdr >> 9) & 1
            mode = (hdr >> 6) & 3
            assert ver == 3 and layer == 1, f"Expected MPEG-1 Layer III, got ver={ver} layer={layer}"
            br = bitrates_v1_l3[br_idx]
            sr = sr_v1[sr_idx]
            assert br > 0 and sr > 0
            ch = 1 if mode == 3 else 2
            if first_meta is None:
                first_meta = (br, sr, ch)
            frame_len = (144000 * br) // sr + pad
            pos += frame_len
            frames += 1
        assert frames > 0 and first_meta is not None, "No valid MP3 frames found"
        br, sr, ch = first_meta
        dur_ms = (frames * 1152 / sr) * 1000.0
        assert 280.0 <= dur_ms <= 400.0, f"MP3 duration out of range: {dur_ms:.2f} ms"
        print("\n=== MP3 Container Verification ===")
        print(f"File          : {mp3_path.name} ({len(data)} bytes)")
        print(f"Stream        : MPEG-1 Layer III, {br} kbps CBR, {sr} Hz, {ch} ch, {frames} frames ({dur_ms:.2f} ms)")

    if ogg_path.exists():
        data = ogg_path.read_bytes()
        assert len(data) > 0, "Empty Ogg file"
        pos = 0
        pages = 0
        max_granule = 0
        vorbis_ch = None
        vorbis_sr = None
        serials = set()
        while pos < len(data):
            assert data[pos : pos + 4] == b"OggS", f"Bad Ogg magic at {pos}"
            granule = struct.unpack_from("<q", data, pos + 6)[0]
            serial = struct.unpack_from("<I", data, pos + 14)[0]
            stored_crc = struct.unpack_from("<I", data, pos + 22)[0]
            n_seg = data[pos + 26]
            seg_tbl = data[pos + 27 : pos + 27 + n_seg]
            body_start = pos + 27 + n_seg
            body_len = sum(seg_tbl)
            page_len = 27 + n_seg + body_len
            buf = bytearray(data[pos : pos + page_len])
            buf[22:26] = b"\x00\x00\x00\x00"
            assert _ogg_crc32(bytes(buf)) == stored_crc, f"Ogg CRC mismatch on page {pages}"
            serials.add(serial)
            if granule > max_granule:
                max_granule = granule
            if pages == 0:
                body = data[body_start : body_start + body_len]
                assert body[:7] == b"\x01vorbis", "Expected Vorbis identification header"
                vorbis_ch = body[11]
                vorbis_sr = struct.unpack_from("<I", body, 12)[0]
            pos += page_len
            pages += 1
        assert vorbis_ch == 1 and vorbis_sr == 44100
        dur_ms = (max_granule / vorbis_sr) * 1000.0
        assert 280.0 <= dur_ms <= 350.0, f"Ogg duration out of range: {dur_ms:.2f} ms"
        print("\n=== Ogg Vorbis Container Verification ===")
        print(f"File          : {ogg_path.name} ({len(data)} bytes)")
        print(
            f"Stream        : Ogg Vorbis, {vorbis_sr} Hz, {vorbis_ch} ch, {pages} pages, "
            f"granule={max_granule} ({dur_ms:.2f} ms), serial={[hex(s) for s in sorted(serials)]}, all CRCs valid"
        )


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Generate unified Flare IM notification tone assets.")
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path(__file__).resolve().parent,
        help="Output directory (default: directory containing this script)",
    )
    parser.add_argument(
        "--verify",
        action="store_true",
        help="Run built-in Python waveform & CAF container assertions after generation",
    )
    args = parser.parse_args(argv)

    out_dir: Path = args.out_dir
    out_dir.mkdir(parents=True, exist_ok=True)

    ffmpeg_bin = shutil.which("ffmpeg")
    gst_bin = shutil.which("gst-launch-1.0")

    pcm = synthesize_pcm_samples()

    wav_path = out_dir / "flare_message_tone.wav"
    caf_path = out_dir / "flare_message_tone.caf"
    mp3_path = out_dir / "flare_message_tone.mp3"
    ogg_path = out_dir / "flare_message_tone.ogg"

    write_wav(wav_path, pcm)
    print(f"[OK] {wav_path.name:24s} ({wav_path.stat().st_size:6d} B) <- python wave (pcm_s16le 44.1kHz mono)")

    caf_backend = encode_caf(wav_path, caf_path, pcm, ffmpeg_bin)
    print(f"[OK] {caf_path.name:24s} ({caf_path.stat().st_size:6d} B) <- {caf_backend}")

    mp3_backend = encode_mp3(wav_path, mp3_path, ffmpeg_bin, gst_bin)
    if mp3_backend:
        print(f"[OK] {mp3_path.name:24s} ({mp3_path.stat().st_size:6d} B) <- {mp3_backend}")
    else:
        print("[GAP] flare_message_tone.mp3 not generated (neither ffmpeg nor gst-launch-1.0 found)", file=sys.stderr)

    ogg_backend = encode_ogg(wav_path, ogg_path, ffmpeg_bin, gst_bin)
    if ogg_backend:
        print(f"[OK] {ogg_path.name:24s} ({ogg_path.stat().st_size:6d} B) <- {ogg_backend}")
    else:
        print("[GAP] flare_message_tone.ogg not generated (neither ffmpeg nor gst-launch-1.0 found)", file=sys.stderr)

    if args.verify:
        print()
        verify_wav_and_caf(wav_path, caf_path)
        verify_mp3_and_ogg(mp3_path, ogg_path)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
