# ELTC Uslapur AC troubleshooting directory

The source is the supplied English edition of `tsd best.pdf`. It covers WAG-5, WAP-4, WAG-7, WAM-4 (6P) and WAP-1. A training document can contain obsolete instructions. Its inclusion in the library does not certify it for operational use.

From the repository root, install PyMuPDF in your Python environment. Then run the following with the original file path.

```powershell
python tools/conventional/build.py "V:/LOCO TSD HUB/loco app books/tsd best.pdf" --render
node tools/publish-book.mjs --conventional --bundle
```

The extractor checks the edition hash before applying page coordinates. It saves the archive, clipped illustrations and book document under `data/book-slices/conventional-ac-tsd`. Re-running without `--render` uses the existing image manifest. The Flutter bundle includes 54 topics in two interface languages, with the technical text in English, plus 46 original illustrations. The last printed page (104) has only a page number. The printed indexes are replaced with navigable topics. Incomplete page references and the empty label for item 4 on page 102 are marked explicitly.

Run the release bundle test in `mobile` with `flutter test test/conventional_reader_test.dart`. Without private assets, the navigation test uses synthetic data. Keep generated assets and admin credentials out of Git.

## Publishing

The publisher uses the existing Electric Loco TSD production API. With admin EMAIL and PASSWORD provided to the process, use `node tools/publish-book.mjs --conventional --stage` for immutable media upload and readback. After all 150 records pass verification, run `node tools/publish-book.mjs --conventional --publish --staged`. The publisher refuses to replace a differing book. Use `--verify-live` instead of the publishing flags for a full readback of the archive, document and mobile catalog.
