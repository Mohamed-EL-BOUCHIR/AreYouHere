import json
import os
import socket
import urllib.request
from typing import List, Optional

from app.core.config import settings


def get_lan_ips() -> List[str]:
    """Retrieves all active non-loopback local network IP addresses."""
    ips = set()
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        primary = s.getsockname()[0]
        s.close()
        if not primary.startswith("127."):
            ips.add(primary)
    except Exception:
        pass

    try:
        hostname = socket.gethostname()
        for ip in socket.gethostbyname_ex(hostname)[2]:
            if not ip.startswith("127."):
                ips.add(ip)
    except Exception:
        pass

    return sorted(list(ips))


def get_public_tunnel_url() -> Optional[str]:
    """Checks PUBLIC_URL or attempts auto-detect from local ngrok instance."""
    if settings.PUBLIC_URL:
        return settings.PUBLIC_URL.rstrip("/")

    env_url = os.getenv("PUBLIC_URL")
    if env_url:
        return env_url.rstrip("/")

    try:
        req = urllib.request.Request(
            "http://127.0.0.1:4040/api/tunnels",
            headers={"User-Agent": "FastAPI-QR-Detector"},
        )
        with urllib.request.urlopen(req, timeout=1) as resp:
            data = json.loads(resp.read().decode())
            tunnels = data.get("tunnels", [])
            for t in tunnels:
                url = t.get("public_url", "")
                if url.startswith("https://") or url.startswith("http://"):
                    return url.rstrip("/")
    except Exception:
        pass

    return None


def render_qr_code_ascii(url: str) -> str:
    """Renders a UTF-8 block QR code for display in terminal."""
    try:
        import qrcode

        qr = qrcode.QRCode(border=1)
        qr.add_data(url)
        qr.make(fit=True)
        matrix = qr.get_matrix()

        lines = []
        for y in range(0, len(matrix), 2):
            row1 = matrix[y]
            row2 = matrix[y + 1] if y + 1 < len(matrix) else [False] * len(row1)
            line = ""
            for c1, c2 in zip(row1, row2):
                if c1 and c2:
                    line += "█"
                elif c1 and not c2:
                    line += "▀"
                elif not c1 and c2:
                    line += "▄"
                else:
                    line += " "
            lines.append(line)
        return "\n".join(lines) + "\n"
    except Exception as e:
        return f"[ Note: Install 'qrcode' to render visual QR code ({e}) ]\n"


def display_terminal_qrs(port: int = 8000) -> None:
    """Prints terminal QR codes for same-device, same-network, and outside-network connection."""
    lan_ips = get_lan_ips()
    public_url = get_public_tunnel_url()

    print("\n" + "=" * 65)
    print(" 🚀 AREYOUHERE BACKEND CONNECTION QR CODES")
    print("=" * 65)

    # 1. Same Device (Localhost & Android Emulator)
    print("\n📱 1. SAME DEVICE (Localhost / Android Emulator)")
    print("   • Localhost:        http://localhost:8000")
    print("   • Android Emulator: http://10.0.2.2:8000")
    print(render_qr_code_ascii("http://10.0.2.2:8000"))

    # 2. Same Network (LAN / Hotspot)
    print("📶 2. SAME NETWORK (Wi-Fi / Hotspot)")
    if lan_ips:
        for ip in lan_ips:
            lan_url = f"http://{ip}:{port}"
            print(f"   • LAN/Hotspot IP: {lan_url}")
            print(render_qr_code_ascii(lan_url))
    else:
        print("   • No active LAN IP detected.")

    # 3. Outside Network (Public Tunnel / Ngrok / WAN)
    print("🌍 3. OUTSIDE NETWORK (Public Internet / Ngrok Tunnel)")
    if public_url:
        print(f"   • Public URL: {public_url}")
        print(render_qr_code_ascii(public_url))
    else:
        print("   • No public tunnel active.")
        print("   💡 Tip: Run `ngrok http 8000` or set `PUBLIC_URL=https://...` in .env")

    print("=" * 65 + "\n")
