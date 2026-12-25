#!/usr/bin/python3
"""Show an OSD when the laptop's physical camera switch is flipped.

The switch sends no key or udev event on the LOQ 15IRX9. It only changes the
webcam's V4L2 "privacy" control, so that is polled. This never streams video.
"""
import fcntl
import glob
import os
import struct
import subprocess
import sys
import time

# Value of the privacy control while the camera is usable (1 = blocked).
PRIVACY_WHEN_ON = 0

VIDIOC_G_CTRL = 0xC008561B
V4L2_CID_PRIVACY = 0x009A0910
OSD = os.path.expanduser("~/.config/sway/osd.sh")


def read_privacy():
    """Privacy value of the built-in camera, or None if it can't be read."""
    for path in glob.glob("/sys/class/video4linux/video*"):
        try:
            with open(path + "/name") as f:
                if not f.read().startswith("Integrated Camera"):
                    continue
            fd = os.open("/dev/" + os.path.basename(path), os.O_RDWR | os.O_NONBLOCK)
            try:
                ctrl = struct.pack("Ii", V4L2_CID_PRIVACY, 0)
                return struct.unpack("Ii", fcntl.ioctl(fd, VIDIOC_G_CTRL, ctrl))[1]
            finally:
                os.close(fd)
        except OSError:
            continue  # metadata node, or camera briefly gone (suspend/resume)
    return None


def main():
    runtime = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
    lock = open(os.path.join(runtime, "camera-monitor.lock"), "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        sys.exit("camera-monitor is already running")

    last = read_privacy()
    while True:
        time.sleep(0.7)
        value = read_privacy()
        if value is None or value == last:
            continue
        if last is not None:
            if value == PRIVACY_WHEN_ON:
                subprocess.run([OSD, "\U000F05A0", "Camera on"])
            else:
                subprocess.run([OSD, "\U000F1737", "Camera off"])
        last = value


main()
