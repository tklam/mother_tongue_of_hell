"""The song that a film is for: made by compose.py from a style and a number, or "pilot": The Empty Chair, whose notes are written out. The number then only decides stage, dancers and camera."""
def song_of(style, seed):
    if style == "pilot": import empty_chair; return empty_chair.s
    import compose; return compose.compose(style, seed)[0]
