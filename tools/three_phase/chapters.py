"""Restore the printed reading order of the 2015 Hindi handbook.

Indices refer to the extracted runs in this edition. Only the principal headings
belong in the jump menu. Numbered points stay in the text below their heading.
"""

# Chapter number: (expected runs, zero-based runs starting major sections).
OUTLINE = {
    1: (1, []),
    2: (24, [0]),
    3: (10, []),
    4: (3, [1, 2]),
    5: (1, []),
    6: (2, [1]),
    7: (23, [0, 5, 6, 8, 10, 14, 21, 22]),
    8: (24, [0, 2, 3, 4, 5, 10, 14, 16, 20, 21, 22]),
    9: (24, [1, 7, 13, 16, 20, 22]),
    10: (34, [0, 6, 7, 8, 11, 14, 15, 19, 22, 24, 28, 32, 33]),
    11: (29, [1, 2, 3, 7, 10, 11, 12, 15, 21, 28]),
    12: (13, [0, 4, 5, 7, 8, 10]),
    13: (39, [1, 8, 12, 16, 19, 21, 29, 37]),
    14: (17, [0, 10, 16]),
    15: (4, [1, 2, 3]),
    16: (2, [0, 1]),
}


def compose_chapter(chapter):
    n = chapter['number']
    if n not in OUTLINE:
        return  # Front matter and the two fault directories have independent entries.
    runs = chapter['slices']
    expected, major = OUTLINE[n]
    assert len(runs) == expected, (n, len(runs))
    blocks = []
    for i, run in enumerate(runs):
        parts = run['blocks']
        if i == 0:
            header_length = 3 if n == 11 else 2
            header = parts[:header_length]
            assert header[0]['text'] == f'अध्याय {n}'
            assert all(b.get('role') == 'heading' for b in header)
            # The reader already prints the chapter number and localized title.
            # Retain the verbatim printed title for searching and comparison.
            for b in header:
                b['role'] = 'chapter'
            blocks.extend(header)
            parts = parts[header_length:]
        for j, block in enumerate(parts):
            if block.get('role') == 'heading':
                if (n, i, j) in {(15, 1, 1), (15, 2, 1), (11, 12, 1), (7, 20, 1)}:
                    assert blocks[-1]['page'] == block['page']
                    blocks[-1]['text'] += ' ' + block['text']
                    continue
                block['role'] = 'heading' if i in major and j == 0 else 'subheading'
            blocks.append(block)
    chapter['slices'] = [dict(
        title=chapter['title'], titleHi=chapter['titleHi'],
        page=chapter['from'], depth=1, blocks=blocks,
    )]
