# Architecture

## Layers

```text
lib/
├── app/                         # app composition
├── core/design/                # Material 3 theme and design tokens
├── features/
│   ├── scan/
│   │   ├── domain/              # entities, repository contracts, geometry, services
│   │   ├── platform/            # Android/iOS MethodChannel adapters
│   │   └── presentation/        # camera, crop, enhance, export
│   ├── library/                 # document model, repository, home screen
│   ├── editor/                  # reserved for non-destructive edit history
│   ├── reader/                  # Phase 2 PDF reader
│   ├── tools/                   # Phase 4 PDF/image tools
│   └── settings/                # preferences and export defaults
└── shared/                      # cross-feature widgets and models
```

## Capture flow

1. `camera` publishes preview frames.
2. Android converts YUV420 luminance into a compact grayscale frame; iOS passes BGRA.
3. `PlatformDocumentScanner` calls `scanpro/document_detector` on a native background thread.
4. Android OpenCV or iOS Vision returns an ordered quadrilateral, confidence, page type, and capture hint.
5. `StableQuadFilter` exponentially smooths corners and requires four stable frames.
6. The high-resolution JPEG is detected again and always opens the crop screen. The original capture is never overwritten.
7. `PerspectiveRectifier` applies an inverse homography with bilinear interpolation.
8. Enhancements are applied to a derived image.
9. The export service writes PDF and/or image files atomically into application-private storage.
10. `LibraryController` adds the result to the private index before the result screen opens.

## Threading

The Flutter camera callback only packages bytes. Native detection is executed on Android's `ExecutorService` and iOS's user-initiated `DispatchQueue`. Rectification and enhancement run away from the UI isolate. UI updates are guarded by `mounted` checks.

## Reliability

- Original captures remain available for a crop redo.
- PDF and image exports use `flush: true` file writes.
- Library metadata is stored in a private Drift/SQLite database; document bytes stay in app-private files.
- A missing native detector returns a low-confidence fallback; weak scenes are routed to manual crop.
- Export documents are named with a sanitized title and UTC-independent local timestamp.

## Planned changes

- Extend the Drift metadata schema with folders, tags, OCR text, and recycle-bin retention.
- Add OCR service and invisible PDF text layer.
- Add batch session state and ordered page repository.
- Add a native dewarp pipeline and benchmark data acquisition.
