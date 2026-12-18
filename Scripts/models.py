"""Fetch pinned checkpoints and pack them for the Mac GPU. Only used at build time."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from zipfile import ZipFile

CACHE = Path(".build/downloads")
MODELS = Path(".build/models")
EN = ("https://huggingface.co/nguyenvulebinh/auto_avsr_visual_trlrwlrs2lrs3vox2avsp_base"
      "/resolve/de73c3a0b4b275103a27f6a5a6b1d12a2a851867/model.safetensors")
TOKENS = ("https://raw.githubusercontent.com/mpc001/auto_avsr/"
          "182b62837773ab01052d4ac21ef1d2203ea7d267/spm/unigram/unigram5000_units.txt")
DRIVE = "https://drive.usercontent.google.com/download?export=download&confirm=t&id="


# Only reuse files that match the output of the pinned conversion.
PACKED = {
    "en": {
        "en.safetensors": "06598a3b9f65a5e3f22443bf3d680f787218669eec36c1a456571d3760bbe374",
        "en.txt": "314d0bb749e93a74262616e2f11b145b82c5f6b18e978c4e9c438fcedaa501fd",
    },
    "es": {
        "es.safetensors": "6e06f70a2f00023d640396e71f9f8fe0a2343236bf001ab33020957ce00c2241",
        "es.txt": "0f35d7882ddb1d6fc337982bdb7b34bf57669b0a4da1a9fd1d4601b13a267a8f",
    },
}


class Unavailable(Exception):
    """The host cannot serve the file. Other languages may still be available."""


def matches(path, sha):
    if not path.is_file():
        return False
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest() == sha


def fetch(name, url, sha):
    path = CACHE / name
    if path.exists():
        if not matches(path, sha):
            raise ValueError(f"Wrong SHA-256 for {path}. Remove or replace this file before retrying.")
        return path

    print(f"Downloading {name}…", file=sys.stderr)
    with tempfile.TemporaryDirectory(dir=CACHE) as scratch:
        part = Path(scratch) / name
        try:
            subprocess.run(["curl", "-fLSs", "--retry", "3", "--connect-timeout", "15",
                            "--proto", "=https", "-o", part, url], check=True)
        except subprocess.CalledProcessError as error:
            raise Unavailable(f"Could not download {name} from the model host.") from error
        if not matches(part, sha):
            with part.open("rb") as file:
                header = file.read(4096).lower()
            if b"quota exceeded" in header and b"google drive" in header:
                raise Unavailable(f"Google Drive reached its download limit for {name}. Try again later.")
            raise ValueError(f"Wrong SHA-256 for {name}. The download was discarded.")
        part.replace(path)
    return path


def spanish(name, identifier, sha, folder):
    import torch

    with ZipFile(fetch(name, DRIVE + identifier, sha)) as archive:
        config = json.loads(archive.read(folder + "/model.json"))
        weights = io.BytesIO(archive.read(folder + "/model.pth"))
        return torch.load(weights, map_location="cpu", weights_only=True), config


def pack(language, weights, tokens):
    from safetensors.torch import save_file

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


def prepare(language, previous):
    expected = PACKED[language]
    for folder in (MODELS, previous):
        if folder and all(matches(folder / name, sha) for name, sha in expected.items()):
            if folder != MODELS:
                for name in expected:
                    shutil.copyfile(folder / name, MODELS / name)
            return
    if language == "en":
        from safetensors.torch import load_file

        table = fetch("en.txt", TOKENS, "29001d967ad290e28f6f1d7d47e07e314354bf67d3b1f494e936fa2fed9a9122")
        tokens = [line.split()[0] for line in table.read_text().splitlines()]
        en = fetch("en.safetensors", EN, "2fa62ba8750af78d45c5dcddc4eb48bb2187cc12a850903171c45302a8422981")
        pack("en", {k.removeprefix("vsr."): v for k, v in load_file(en).items()},
             ["<blank>", *tokens, "<eos>"])
    else:
        es, config = spanish("es.zip", "17VZMnMcsR4rqhQkqxEQNFCOh7Y8NAzFJ",
                             "b4cb6c8870234ec0c0fd916d0b1621f0a3d00f689041c9a86c8102945661de7a",
                             "CMUMOSEAS_V_ES_WER44.5")
        lm, _ = spanish("es-lm.zip", "1TNweJfgMEIrXJhzY02IxhWuu-2QWc1eU",
                        "abb45d86a2f6307a68ebd7d408a3f30b9756215c4687c86f7082fa6fee9fab97", "lm_es")
        es.update({"lm." + k: v for k, v in lm.items()})
        pack("es", es, config[2]["char_list"])


def prepare_languages(mode, previous=None):
    ready = []
    for language in PACKED if mode in ("auto", "both") else [mode]:
        try:
            prepare(language, previous)
        except Unavailable as error:
            if mode != "auto":
                raise
            print(f"Skipping {language}. {error}", file=sys.stderr)
        else:
            ready.append(language)
    if not ready:
        raise Unavailable("No models are available. See docs/models.md for download instructions.")
    return ready


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["auto", "both", *PACKED], nargs="?", default="both")
    parser.add_argument("--reuse-from", type=Path)
    args = parser.parse_args()
    CACHE.mkdir(parents=True, exist_ok=True)
    MODELS.mkdir(parents=True, exist_ok=True)
    try:
        print(" ".join(prepare_languages(args.mode, args.reuse_from)))
    except (Unavailable, ValueError) as error:
        sys.exit(str(error))
