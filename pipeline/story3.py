"""In This Town: 100 Lies, Part 2."""
SPEAKER = 800
LENGTH = 0.88
TITLE = "In This Town, You Only Get 100 Lies. Part 2"
STORY = [
    ("Last time, I had one lie left. And every person from the house on Maple Street was standing on my lawn.", [], 0),
    ("Nobody in that crowd had spoken in years.", [], 0),
    ("My mom grabbed my arm and whispered, don't open the door.", [], 0),
    ("I opened the door.", [], 0),
    ("An old woman stepped forward. The number on her wrist said zero.", [], 0),
    ("And in this town, when a zero speaks, it has to be the truth.", [], 0),
    ("She looked right at me and said, your lies were never yours to lose.", [], 0),
    ("Here's the rule nobody talks about. In this town, parents can spend their children's lies.", [], 0),
    ("Every lie your mom tells, she can take from you, instead of from herself.", [], 0),
    ("I turned around. My mom was standing in the hallway.", [], 0),
    ("I grabbed her wrist and looked.", [], 0),
    ("One hundred. Not a single lie used. In forty years.", [], 0),
    ("She'd been spending mine. Since the day I was born.", [], 0),
    ("Then the old woman whispered, there's one more thing you should know.", [], 0),
    ("Why do you think we all live in that house?", [], 0),
    ("Every single one of us was her child.", [], 0),
    ("Comment part three if you want to know what I did next.", [], 0),
]
HIGHLIGHT = {"lie", "lies", "zero.", "truth.", "door.", "hundred.", "mine.", "child.", "three", "never"}
CROWD_FROM = 0
OPEN_FROM = 0


def shots(WX, CX, GX, KX, KY, ZX, ZY, DX, DY):
    wr = lambda n, a, b, lens=44: ("wrist", n, a, b, (WX - 0.4, 0, 1.2), (WX - 0.4, 0, 1.2), lens)
    return {
        0: [("night", None, (40, 30, 12), (34, 32, 10), (26, 14, 1), (26, 14, 1), 28),
            ("night", None, (26.7, 13.0, 4.6), (26.7, 13.0, 4.3), (26.7, 19, 1.0), (26.7, 19, 1.3), 20)],
        1: [("night", None, (20, 20, 2.2), (21.5, 19, 2.2), (26, 14.8, 1.8), (26, 14.8, 1.8), 30)],
        2: [("night_in", None, (KX - 1, KY - 3, 2.2), (KX - 0.6, KY - 2.2, 2.3), (KX + 1.4, KY + 2.2, 2.3), (KX + 1.4, KY + 2.2, 2.3), 45)],
        3: [("door", None, (DX, DY - 3, 1.8), (DX, DY - 1.2, 1.8), (DX, DY + 2.8, 1.8), (DX, DY + 2.8, 1.9), 30)],
        4: [("night", None, (25.5, 13.2, 2.4), (25.5, 13.4, 2.4), (24.1, 14.4, 2.2), (24.1, 14.4, 2.3), 38), wr("0", (WX - 2.5, -4.5, 3.2), (WX - 1.5, -3.3, 2.6))],
        5: [("night", None, (30, 11, 3), (28, 12, 2.8), (25, 15, 2), (25, 15, 2), 28)],
        6: [("night", None, (24.6, 13.0, 2.4), (24.4, 13.3, 2.4), (24.1, 14.4, 2.3), (24.1, 14.4, 2.3), 45)],
        7: [("night", None, (-60, -60, 60), (-50, -66, 58), (0, 0, 0), (0, 0, 0), 26), ("indoor", None, (CX - 6, -6, 4.5), (CX - 4, -5, 4), (CX, 3, 1.5), (CX, 3, 1.5), 26)],
        8: [("indoor", None, (KX - 5, KY - 5, 3), (KX - 4, KY - 4, 2.8), (KX, KY + 1.6, 1.8), (KX, KY + 1.6, 1.8), 30),
            wr("37", (WX - 0.6, -2.6, 2.4), (WX - 0.5, -2.3, 2.3), 50)],
        9: [("night_in", None, (KX - 5, KY - 4, 2.4), (KX - 4.5, KY - 3.5, 2.4), (KX + 1.4, KY + 2.2, 2.2), (KX + 1.4, KY + 2.2, 2.2), 32)],
        10: [wr("100", (WX - 3, -5, 4), (WX - 1.2, -3, 2.6), 42)],
        11: [wr("100", (WX - 0.6, -2.5, 2.4), (WX - 0.4, -2.2, 2.3), 50)],
        12: [("indoor", None, (CX + 5, -6, 5), (CX + 3, -6, 4.5), (CX - 1, 1, 1), (CX - 2, 1, 1), 28),
             ("indoor", None, (KX - 2.5, KY - 1.5, 2.6), (KX - 2.2, KY - 1.1, 2.6), (KX + 1.4, KY + 2.2, 2.3), (KX + 1.4, KY + 2.2, 2.3), 40)],
        13: [("night", None, (24.6, 13.0, 2.4), (24.5, 13.2, 2.4), (24.1, 14.4, 2.3), (24.1, 14.4, 2.3), 55)],
        14: [("night", None, (26.7, 14.5, 2), (26.7, 15.6, 2.4), (26.7, 21, 3), (26.7, 21, 3.5), 30)],
        15: [("indoor_dim", None, (ZX, ZY - 5.5, 3.2), (ZX, ZY - 3.8, 2.8), (ZX, ZY + 1.5, 1.6), (ZX, ZY + 1.5, 1.6), 26),
             ("night", None, (26.7, 13.0, 4.6), (26.7, 13.0, 4.0), (26.7, 16, 1.0), (26.7, 16, 1.6), 22)],
        16: [("night", None, (40, 30, 12), (34, 32, 10), (26, 14, 1), (26, 14, 1), 28)],
    }
