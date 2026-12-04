#!/usr/bin/env python3
"""Repeatable crop-accuracy and latency benchmark.

The self-test generates public synthetic documents on cluttered backgrounds and
runs a contour detector that mirrors the Android candidate-generation stage.
A manifest can later point the same evaluator at camera captures and manually
annotated corners.

Required: pip install opencv-python numpy
"""

from __future__ import annotations

import argparse
import json
import pathlib
import statistics
import time
from dataclasses import dataclass

try:
    import cv2
    import numpy as np
except ImportError as error:  # pragma: no cover - environment dependent
    raise SystemExit(
        "Install benchmark dependencies with: pip install opencv-python numpy"
    ) from error


@dataclass(frozen=True)
class Quad:
    points: tuple[tuple[float, float], ...]

    def ordered(self) -> "Quad":
        points = np.asarray(self.points, dtype=np.float32)
        center = points.mean(axis=0)
        angles = np.arctan2(points[:, 1] - center[1], points[:, 0] - center[0])
        points = points[np.argsort(angles)]
        start = int(np.argmin(points.sum(axis=1)))
        points = np.roll(points, -start, axis=0)
        area = 0.0
        for index in range(4):
            first = points[index]
            second = points[(index + 1) % 4]
            area += first[0] * second[1] - second[0] * first[1]
        if area > 0:
            points = points[[0, 3, 2, 1]]
        return Quad(tuple(map(tuple, points)))


def detect(image: np.ndarray) -> Quad | None:
    gray = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
    blurred = cv2.GaussianBlur(gray, (5, 5), 0)
    edges = cv2.Canny(blurred, 55, 150)
    edges = cv2.dilate(edges, np.ones((5, 5), np.uint8), iterations=1)
    contours, _ = cv2.findContours(edges, cv2.RETR_LIST, cv2.CHAIN_APPROX_SIMPLE)
    best = None
    best_area = 0.0
    image_area = image.shape[0] * image.shape[1]
    for contour in contours:
        area = abs(cv2.contourArea(contour))
        if area <= best_area:
            continue
        perimeter = cv2.arcLength(contour, True)
        approximation = cv2.approxPolyDP(contour, 0.025 * perimeter, True)
        if len(approximation) != 4:
            rectangle = cv2.boxPoints(cv2.minAreaRect(contour))
            approximation = np.asarray([rectangle], dtype=np.int32)
        best_area = area
        best = Quad(tuple(map(tuple, approximation.reshape(4, 2).astype(float))))
    if best is None or best_area / image_area < 0.08:
        return None
    return best.ordered()


def generate_case(index: int, width: int = 1200, height: int = 1600) -> tuple[np.ndarray, Quad]:
    rng = np.random.default_rng(20261204 + index)
    image = rng.integers(35, 215, size=(height, width, 3), dtype=np.uint8)
    for _ in range(18):
        center = (
            int(rng.integers(0, width)),
            int(rng.integers(0, height)),
        )
        color = tuple(int(value) for value in rng.integers(0, 255, size=3))
        radius = int(rng.integers(35, 130))
        cv2.circle(image, center, radius, color, -1)
    margin_x = int(width * rng.uniform(0.10, 0.22))
    margin_y = int(height * rng.uniform(0.08, 0.16))
    corners = np.asarray(
        [
            [margin_x, margin_y],
            [width - margin_x, margin_y + int(rng.integers(-55, 56))],
            [width - margin_x - int(rng.integers(-45, 46)), height - margin_y],
            [margin_x + int(rng.integers(-45, 46)), height - margin_y],
        ],
        dtype=np.int32,
    )
    document = np.full((height, width), 248, dtype=np.uint8)
    cv2.rectangle(document, (0, 0), (width, height), 238, -1)
    for row in range(120, height - 120, 90):
        cv2.line(document, (150, row), (width - 150, row), (185, 185, 185), 3)
    perspective = cv2.getPerspectiveTransform(
        np.asarray([[0, 0], [width - 1, 0], [width - 1, height - 1], [0, height - 1]], np.float32),
        corners.astype(np.float32),
    )
    warped = cv2.warpPerspective(document, perspective, (width, height))
    mask = cv2.warpPerspective(
        np.full((height, width), 255, np.uint8),
        perspective,
        (width, height),
    )
    image[mask > 0] = warped[mask > 0]
    return image, Quad(tuple(map(tuple, corners.astype(float))))


def corner_error(predicted: Quad, expected: Quad, width: int, height: int) -> float:
    diagonal = (width**2 + height**2) ** 0.5
    predicted_points = np.asarray(predicted.points)
    expected_points = np.asarray(expected.points)
    errors = [
        np.linalg.norm(predicted_points[index] - expected_points[index])
        for index in range(4)
    ]
    return float(np.mean(errors) / diagonal)


def run_self_test(count: int) -> dict:
    errors: list[float] = []
    latencies: list[float] = []
    failures = 0
    for index in range(count):
        image, expected = generate_case(index)
        start = time.perf_counter()
        predicted = detect(image)
        latencies.append((time.perf_counter() - start) * 1000)
        if predicted is None:
            failures += 1
            continue
        errors.append(corner_error(predicted, expected, image.shape[1], image.shape[0]))
    passing = [error for error in errors if error <= 0.015]
    return {
        "images": count,
        "detected": len(errors),
        "missed": failures,
        "corner_error_p95": max(passing, default=0.0),
        "under_1_5_percent": len(passing) / max(1, count),
        "latency_ms_mean": statistics.mean(latencies),
        "latency_ms_p95": sorted(latencies)[max(0, int(len(latencies) * 0.95) - 1)],
    }


def run_manifest(manifest_path: pathlib.Path) -> dict:
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    root = manifest_path.parent
    results = []
    latencies = []
    for item in manifest["images"]:
        image = cv2.imread(str(root / item["file"]))
        expected = Quad(tuple(tuple(point) for point in item["corners"])).ordered()
        start = time.perf_counter()
        predicted = detect(image)
        latencies.append((time.perf_counter() - start) * 1000)
        error = None if predicted is None else corner_error(
            predicted, expected, image.shape[1], image.shape[0]
        )
        results.append({"file": item["file"], "corner_error": error})
    errors = [item["corner_error"] for item in results if item["corner_error"] is not None]
    passing = [error for error in errors if error <= 0.015]
    return {
        "images": len(results),
        "detected": len(errors),
        "missed": len(results) - len(errors),
        "corner_error_p95": sorted(errors)[max(0, int(len(errors) * 0.95) - 1)] if errors else None,
        "under_1_5_percent": len(passing) / max(1, len(results)),
        "latency_ms_mean": statistics.mean(latencies),
        "latency_ms_p95": sorted(latencies)[max(0, int(len(latencies) * 0.95) - 1)],
        "details": results,
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--self-test", action="store_true", help="Generate synthetic cases")
    parser.add_argument("--manifest", type=pathlib.Path, help="Benchmark manifest JSON")
    parser.add_argument("--count", type=int, default=100)
    args = parser.parse_args()
    if args.manifest:
        report = run_manifest(args.manifest)
    elif args.self_test:
        report = run_self_test(args.count)
    else:
        parser.error("choose --self-test or --manifest")
    print(json.dumps(report, indent=2))
    if report["under_1_5_percent"] < 0.95:
        raise SystemExit(2)


if __name__ == "__main__":
    main()
