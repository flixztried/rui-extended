#!/usr/bin/env python3
# RUI Extended: inject a CODM gear section into OPLUS sys_thermal_control_config.xml.
# Text-level splice (no XML re-serialization) so stock formatting stays byte-identical.
import sys
import xml.etree.ElementTree as ET

MARKER = "com.activision.callofduty.shooter"
ANCHOR = "        </specific>"

SECTION = """            <com.activision.callofduty.shooter-com.garena.codm>
                <gear_config tempGear="2"
                cpu="-1" gpu="-1" restrict="0" brightness="0" charge="8" modem="0" disFlashlight="0"
                stopCameraVideo="0" cameraBrightness="255" disCamera="0" disWifiHotSpot="0" disTorch="0" disFrameInsert="0" fps="0" refreshRate="0"/>

                <gear_config tempGear="3"
                cpu="-1" gpu="-1" restrict="0" brightness="0" charge="4" modem="0" disFlashlight="0"
                stopCameraVideo="0" cameraBrightness="255" disCamera="0" disWifiHotSpot="0" disTorch="0" disFrameInsert="0" fps="0" refreshRate="0"/>

                <gear_config tempGear="4"
                cpu="-1" gpu="-1" restrict="0" brightness="0" charge="2" modem="0" disFlashlight="0"
                stopCameraVideo="0" cameraBrightness="255" disCamera="0" disWifiHotSpot="0" disTorch="0" disFrameInsert="0" fps="0" refreshRate="0"/>

                <gear_config tempGear="8"
                cpu="-1" gpu="-1" restrict="0" brightness="0" charge="2" modem="0" disFlashlight="0"
                stopCameraVideo="0" cameraBrightness="255" disCamera="0" disWifiHotSpot="0" disTorch="0" disFrameInsert="0" fps="0" refreshRate="0"/>

                <gear_config tempGear="10"
                cpu="-1" gpu="-1" restrict="0" brightness="0" charge="2" modem="0" disFlashlight="1"
                stopCameraVideo="0" cameraBrightness="200" disCamera="0" disWifiHotSpot="0" disTorch="1" disFrameInsert="0" fps="0" refreshRate="0"/>

                <gear_config tempGear="11"
                cpu="-1" gpu="-1" restrict="0" brightness="0" charge="2" modem="0" disFlashlight="1"
                stopCameraVideo="1" cameraBrightness="200" disCamera="0" disWifiHotSpot="1" disTorch="1" disFrameInsert="0" fps="0" refreshRate="0"/>

                <gear_config tempGear="12"
                cpu="-1" gpu="-1" restrict="0" brightness="0" charge="2" modem="0" disFlashlight="1"
                stopCameraVideo="1" cameraBrightness="200" disCamera="1" disWifiHotSpot="1" disTorch="1" disFrameInsert="0" fps="0" refreshRate="0"/>

                <gear_config tempGear="15"
                cpu="7" gpu="4" restrict="0" brightness="11" charge="1" modem="3" disFlashlight="1"
                stopCameraVideo="1" cameraBrightness="80" disCamera="1" disWifiHotSpot="1" disTorch="1" disFrameInsert="0" fps="0" refreshRate="0"/>

                <gear_config tempGear="16"
                cpu="9" gpu="4" restrict="5" brightness="11" charge="1" modem="3" disFlashlight="1"
                stopCameraVideo="1" cameraBrightness="80" disCamera="1" disWifiHotSpot="1" disTorch="1" disFrameInsert="0" fps="0" refreshRate="0"/>
            </com.activision.callofduty.shooter-com.garena.codm>
"""

def main():
    if len(sys.argv) != 2:
        print("usage: patch_thermal_xml.py <sys_thermal_control_config.xml>")
        return 2
    path = sys.argv[1]
    src = open(path, encoding="utf-8").read()
    if MARKER in src:
        print("[thermal-xml] CODM section already present; nothing to do")
        return 0
    if src.count(ANCHOR) != 1:
        print("[thermal-xml] ERROR: expected exactly one </specific> anchor, found %d"
              % src.count(ANCHOR))
        return 1
    new = src.replace(ANCHOR, SECTION + ANCHOR, 1)
    ET.fromstring(new)
    with open(path, "w", encoding="utf-8") as f:
        f.write(new)
    print("[thermal-xml] inserted 10 gear_config entries for CODM (+%d bytes)"
          % (len(new) - len(src)))
    return 0

sys.exit(main())
