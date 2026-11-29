"""Approximate colour-blindness simulation (Machado 2009, severity 1.0) for review screenshots."""
import sys
import numpy as np
from PIL import Image

M = {
    "protanopia": np.array([[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]]),
    "deuteranopia": np.array([[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]]),
}


def to_lin(c):
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def to_srgb(c):
    c = np.clip(c, 0, 1)
    return (np.where(c <= 0.0031308, c * 12.92, 1.055 * (c ** (1 / 2.4)) - 0.055) * 255).astype(np.uint8)


def simulate(src, kind, dst):
    a = np.asarray(Image.open(src).convert("RGB"), dtype=np.float64)
    Image.fromarray(to_srgb(to_lin(a) @ M[kind].T)).save(dst)


if __name__ == "__main__":
    simulate(sys.argv[1], sys.argv[2], sys.argv[3])
