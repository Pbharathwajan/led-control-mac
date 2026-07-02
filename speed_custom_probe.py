"""Two probes for on-device animation control:
A) undocumented pattern-SPEED command (by analogy with the 7E-family cmd 02)
B) remaining custom-pattern modes (ordinals we didn't try last time)
Watch the strip and report per step."""
import asyncio
from bleak import BleakClient, BleakScanner

ADDR = "1B058C69-3406-2DC7-120A-C0820129DDFA"
CHAR = "0000ffe1-0000-1000-8000-00805f9b34fb"


async def tx(c, hexs):
    await c.write_gatt_char(CHAR, bytes.fromhex(hexs.replace(" ", "")), response=False)


async def main():
    dev = await BleakScanner.find_device_by_address(ADDR, timeout=15)
    if not dev:
        print("device not found")
        return
    async with BleakClient(dev) as c:
        print("connected:", c.is_connected)
        await tx(c, "7B FF 04 01 FF FF FF FF BF")   # power on

        # ---- Phase A: speed probe on a clearly-moving pattern
        await tx(c, "7B FF 03 03 FF FF FF FF BF")   # pattern 3 = Forward 7 Colors
        print(">>> A0: baseline pattern speed (5s)")
        await asyncio.sleep(5)
        print(">>> A1: speed=5 slow guess, layout 7B FF 02 v 00 (6s) — slower?")
        await tx(c, "7B FF 02 05 00 FF FF FF BF")
        await asyncio.sleep(6)
        print(">>> A2: speed=100 fast guess, same layout (6s) — faster?")
        await tx(c, "7B FF 02 64 00 FF FF FF BF")
        await asyncio.sleep(6)
        print(">>> A3: speed slow, brightness-style layout 7B FF 02 adj v 00 (6s)")
        await tx(c, "7B FF 02 01 05 00 FF FF BF")
        await asyncio.sleep(6)

        # ---- Phase B: custom-pattern modes not yet tried
        print(">>> B: loading custom colors cyan+white")
        await tx(c, "7B 01 0E FD 00 FF FF 02 BF")   # slot 1 = cyan
        await asyncio.sleep(0.3)
        await tx(c, "7B 02 0E FD FF FF FF 02 BF")   # slot 2 = white
        await asyncio.sleep(0.3)
        for o, name in [(2, "FW"), (3, "FS"), (6, "FL"), (7, "HO"), (4, "AC/off?")]:
            print(f">>> B mode {name} (ordinal {o}) — 5s, any cyan/white animation?")
            await tx(c, f"7B FF 13 {o:02X} FF FF FF FF BF")
            await asyncio.sleep(5)
        print(">>> B direction-after-mode (5s)")
        await tx(c, "7B FF 0D 00 FF FF FF FF BF")
        await asyncio.sleep(5)

        # restore something sane
        await tx(c, "7B FF 07 00 FF FF 00 FF BF")   # solid cyan
        print("done — left solid cyan")


if __name__ == "__main__":
    asyncio.run(main())
