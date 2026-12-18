"""Fetch pinned checkpoints and pack them for the Mac GPU. Only used at build time."""
import hashlib
import io
import json
from pathlib import Path
import subprocess
from zipfile import ZipFile

import torch
from safetensors.torch import load_file, save_file

CACHE = Path(".build/downloads")
MODELS = Path(".build/models")
EN = ("https://huggingface.co/nguyenvulebinh/auto_avsr_visual_trlrwlrs2lrs3vox2avsp_base"
      "/resolve/de73c3a0b4b275103a27f6a5a6b1d12a2a851867/model.safetensors")
TOKENS = ("https://raw.githubusercontent.com/mpc001/auto_avsr/"
          "182b62837773ab01052d4ac21ef1d2203ea7d267/spm/unigram/unigram5000_units.txt")
DRIVE = "https://drive.usercontent.google.com/download?export=download&confirm=t&id="


def fetch(name, url, sha):
    path = CACHE / name
    if not path.exists():
        part = path.with_suffix(".part")
        subprocess.run(["curl", "-fLSs", "--retry", "3", "-o", part, url], check=True)
        part.replace(path)
    with path.open("rb") as file:
        if hashlib.file_digest(file, "sha256").hexdigest() != sha:
            path.unlink()
            raise ValueError(f"Bad checksum for {name}. Run setup again.")
    return path


def spanish(name, identifier, sha, folder):
    with ZipFile(fetch(name, DRIVE + identifier, sha)) as archive:
        config = json.loads(archive.read(folder + "/model.json"))
        weights = io.BytesIO(archive.read(folder + "/model.pth"))
        return torch.load(weights, map_location="cpu", weights_only=True), config


def pack(language, weights, tokens):
    # MLX uses channels last. Fuse each convolution with its batch normalization.
    for key in list(weights):
        if not key.endswith(".running_mean"):
            continue
        norm = key.removesuffix("running_mean")
        if norm.endswith(".norm."):
            conv = norm.removesuffix("norm.") + "depthwise_conv."
        elif norm.endswith(".1."):
            conv = norm.removesuffix("1.") + "0."
        else:
            conv = norm.replace(".bn", ".conv")
        w = weights[conv + "weight"]
        b = weights.get(conv + "bias", 0)
        scale = weights.pop(norm + "weight") / (weights.pop(norm + "running_var") + 1e-5).sqrt()
        weights[conv + "weight"] = w * scale.view(-1, *([1] * (w.ndim - 1)))
        weights[conv + "bias"] = (b - weights.pop(key)) * scale + weights.pop(norm + "bias")
        weights.pop(norm + "num_batches_tracked")
    for key, w in weights.items():
        if w.ndim >= 3:
            w = w.movedim(1, -1)
        if "pointwise_cov" in key and w.ndim == 3:
            w = w.squeeze(1)
        weights[key] = w.half().contiguous()
    (MODELS / f"{language}.txt").write_text("\n".join(tokens) + "\n")
    save_file(weights, MODELS / f"{language}.safetensors")


def main():
    CACHE.mkdir(parents=True, exist_ok=True)
    MODELS.mkdir(parents=True, exist_ok=True)
    table = fetch("en.txt", TOKENS, "29001d967ad290e28f6f1d7d47e07e314354bf67d3b1f494e936fa2fed9a9122")
    tokens = [line.split()[0] for line in table.read_text().splitlines()]
    en = fetch("en.safetensors", EN, "2fa62ba8750af78d45c5dcddc4eb48bb2187cc12a850903171c45302a8422981")
    pack("en", {k.removeprefix("vsr."): v for k, v in load_file(en).items()},
         ["<blank>", *tokens, "<eos>"])
    es, config = spanish("es.zip", "17VZMnMcsR4rqhQkqxEQNFCOh7Y8NAzFJ",
                         "b4cb6c8870234ec0c0fd916d0b1621f0a3d00f689041c9a86c8102945661de7a",
                         "CMUMOSEAS_V_ES_WER44.5")
    lm, _ = spanish("es-lm.zip", "1TNweJfgMEIrXJhzY02IxhWuu-2QWc1eU",
                    "abb45d86a2f6307a68ebd7d408a3f30b9756215c4687c86f7082fa6fee9fab97", "lm_es")
    es.update({"lm." + k: v for k, v in lm.items()})
    pack("es", es, config[2]["char_list"])


if __name__ == "__main__":
    main()
