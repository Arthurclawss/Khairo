"""Recorta a folha aprovada do Khairo em 13 sprites RGBA para o rig Godot."""

from __future__ import annotations

import argparse
from collections import deque
from pathlib import Path

from PIL import Image, ImageDraw


# Regiões não sobrepostas da folha 1254x1254. Cada região contém uma peça.
REGIONS = {
    "head": (0, 0, 390, 390),
    "torso": (390, 0, 850, 410),
    "shorts": (820, 0, 1254, 410),
    "rear_upper_arm": (0, 390, 370, 690),
    "lead_upper_arm": (370, 390, 650, 700),
    "rear_forearm": (630, 390, 1000, 700),
    "lead_forearm": (990, 390, 1254, 720),
    "rear_thigh": (0, 680, 380, 970),
    "lead_thigh": (370, 680, 690, 1010),
    "rear_shin": (690, 680, 1000, 970),
    "lead_shin": (990, 680, 1254, 1010),
    "rear_foot": (230, 960, 620, 1254),
    "lead_foot": (680, 960, 1120, 1254),
}


def _trim_with_padding(image: Image.Image, padding: int) -> Image.Image:
    alpha = image.getchannel("A")
    bbox = alpha.getbbox()
    if bbox is None:
        raise ValueError("Região sem pixels visíveis")
    left, top, right, bottom = bbox
    left = max(0, left - padding)
    top = max(0, top - padding)
    right = min(image.width, right + padding)
    bottom = min(image.height, bottom + padding)
    return image.crop((left, top, right, bottom))


def _keep_largest_component(image: Image.Image) -> Image.Image:
    """Descarta pedaços de outras células e poeira, preservando a peça principal."""
    alpha = image.getchannel("A")
    alpha_pixels = alpha.load()
    width, height = image.size
    visited = bytearray(width * height)
    largest: list[tuple[int, int]] = []

    for y in range(height):
        for x in range(width):
            index = y * width + x
            if visited[index] or alpha_pixels[x, y] == 0:
                continue
            visited[index] = 1
            queue = deque([(x, y)])
            component: list[tuple[int, int]] = []
            while queue:
                current_x, current_y = queue.popleft()
                component.append((current_x, current_y))
                for offset_y in (-1, 0, 1):
                    for offset_x in (-1, 0, 1):
                        if offset_x == 0 and offset_y == 0:
                            continue
                        next_x = current_x + offset_x
                        next_y = current_y + offset_y
                        if not (0 <= next_x < width and 0 <= next_y < height):
                            continue
                        next_index = next_y * width + next_x
                        if visited[next_index] or alpha_pixels[next_x, next_y] == 0:
                            continue
                        visited[next_index] = 1
                        queue.append((next_x, next_y))
            if len(component) > len(largest):
                largest = component

    kept = Image.new("RGBA", image.size, (0, 0, 0, 0))
    source_pixels = image.load()
    kept_pixels = kept.load()
    for x, y in largest:
        kept_pixels[x, y] = source_pixels[x, y]
    return kept


def _decontaminate_transparent_edge(image: Image.Image, radius: int = 3) -> Image.Image:
    """Copia cor interior para pixels de borda, preservando o alpha original."""
    source = image.copy().convert("RGBA")
    output = source.copy()
    src = source.load()
    dst = output.load()
    width, height = source.size

    for y in range(height):
        for x in range(width):
            r, g, b, alpha = src[x, y]
            if alpha == 0:
                dst[x, y] = (0, 0, 0, 0)
                continue

            touches_transparency = False
            for oy in (-1, 0, 1):
                for ox in (-1, 0, 1):
                    nx, ny = x + ox, y + oy
                    if 0 <= nx < width and 0 <= ny < height and src[nx, ny][3] == 0:
                        touches_transparency = True
                        break
                if touches_transparency:
                    break
            if not touches_transparency and alpha >= 220:
                continue

            best = (r, g, b, alpha)
            best_alpha = alpha
            for oy in range(-radius, radius + 1):
                for ox in range(-radius, radius + 1):
                    nx, ny = x + ox, y + oy
                    if not (0 <= nx < width and 0 <= ny < height):
                        continue
                    candidate = src[nx, ny]
                    if candidate[3] > best_alpha:
                        best = candidate
                        best_alpha = candidate[3]
            dst[x, y] = (best[0], best[1], best[2], alpha)

    return output


def _build_preview(pieces: dict[str, Image.Image], destination: Path) -> None:
    cell_size = 380
    columns = 4
    rows = 4
    preview = Image.new("RGB", (columns * cell_size, rows * cell_size), (36, 38, 43))
    draw = ImageDraw.Draw(preview)
    for index, (name, piece) in enumerate(pieces.items()):
        column = index % columns
        row = index // columns
        left = column * cell_size
        top = row * cell_size
        for y in range(top, top + cell_size, 24):
            for x in range(left, left + cell_size, 24):
                tone = 62 if ((x - left) // 24 + (y - top) // 24) % 2 == 0 else 50
                draw.rectangle((x, y, x + 23, y + 23), fill=(tone, tone, tone))
        scale = min((cell_size - 32) / piece.width, (cell_size - 54) / piece.height, 1.0)
        fitted = piece.resize(
            (max(1, round(piece.width * scale)), max(1, round(piece.height * scale))),
            Image.Resampling.LANCZOS,
        )
        x = left + (cell_size - fitted.width) // 2
        y = top + 28 + (cell_size - 38 - fitted.height) // 2
        preview.paste(fitted, (x, y), fitted)
        draw.text((left + 8, top + 7), name, fill=(255, 255, 255))
    destination.parent.mkdir(parents=True, exist_ok=True)
    preview.save(destination, "PNG", optimize=True)


def _remove_generator_residue(image: Image.Image, alpha_threshold: int = 32) -> Image.Image:
    """Remove os milhares de pixels quase transparentes deixados pelo gerador."""
    cleaned = image.copy().convert("RGBA")
    pixels = cleaned.load()
    for y in range(cleaned.height):
        for x in range(cleaned.width):
            r, g, b, alpha = pixels[x, y]
            if alpha <= alpha_threshold:
                pixels[x, y] = (0, 0, 0, 0)
    return cleaned


def slice_sheet(input_path: Path, output_dir: Path, padding: int, preview_path: Path | None) -> None:
    sheet = Image.open(input_path).convert("RGBA")
    if sheet.size != (1254, 1254):
        raise ValueError(f"Folha inesperada: {sheet.size}; esperado: (1254, 1254)")
    if sheet.getchannel("A").getextrema()[0] != 0:
        raise ValueError("A folha não possui fundo transparente")
    sheet = _remove_generator_residue(sheet)

    output_dir.mkdir(parents=True, exist_ok=True)
    pieces: dict[str, Image.Image] = {}
    for name, bounds in REGIONS.items():
        piece = sheet.crop(bounds)
        piece = _keep_largest_component(piece)
        piece = _trim_with_padding(piece, padding)
        piece = _decontaminate_transparent_edge(piece)
        destination = output_dir / f"khairo_{name}.png"
        piece.save(destination, "PNG", optimize=True)
        pieces[name] = piece
        print(f"{name:16s} {piece.width:4d}x{piece.height:<4d} -> {destination}")
    if preview_path is not None:
        _build_preview(pieces, preview_path)
        print(f"preview          -> {preview_path}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--padding", type=int, default=12)
    parser.add_argument("--preview", type=Path)
    args = parser.parse_args()
    slice_sheet(args.input, args.output, args.padding, args.preview)


if __name__ == "__main__":
    main()
