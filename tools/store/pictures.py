"""What the pages in the shops show, one picture after the other. The words are Turkish, like the shop pages.

`mark` is the part of the title that stands on a stroke of the highlighter. `screen` is a picture that
`make store-screens` took of the running app, `art` a drawing in tools/store/art, and `layout` says where it lies.
A large one lies under the words of the screen, which end at `words_end` of its height. `begin` is the part of the
height that is left out above. Both are given for a phone and for a tablet. `whole` is a page that fills a tablet from
edge to edge; the others have their words in the middle there. Google Play takes the first eight.
"""

PICTURES = [
    {
        "name": "hikaye",
        "ground": "yellow",
        "title": ["Hikâyelerle", "İngilizce öğren"],
        "mark": "Hikâyelerle",
        "badge": "Dinle, oku, anla",
        "screen": "reader",
        "art": "world",
        "layout": "hero",
    },
    {
        "name": "takip",
        "ground": "blue",
        "title": ["Okunan kelimeyi", "gözünle takip et"],
        "mark": "takip et",
        "screen": "reader",
        "art": "read",
    },
    {
        "name": "anlam",
        "ground": "pink",
        "title": ["Kelimeye dokun,", "anlamını gör"],
        "mark": "dokun,",
        "screen": "bubble",
        "art": "word",
    },
    {
        "name": "hiz",
        "ground": "green",
        "title": ["Tane tane dinle,", "hızını sen seç"],
        "mark": "Tane tane",
        "screen": "settings",
        "begin": (0, 0.26),
        "art": "speed",
        "layout": "top",
    },
    {
        "name": "seviye",
        "ground": "orange",
        "title": ["Seviyene uygun", "kısa hikâyeler"],
        "mark": "Seviyene",
        "screen": "library",
        "whole": True,
        "art": "shelf",
    },
    {
        "name": "test",
        "ground": "yellow",
        "title": ["Hikâye bitince", "kendini dene"],
        "mark": "kendini dene",
        "screen": "quiz",
        "art": "quiz",
        "layout": "large",
        "words_end": (0.53, 0.35),
    },
    {
        "name": "tekrar",
        "ground": "pen",
        "title": ["Öğrendiğin", "kelimeleri unutma"],
        "mark": "unutma",
        "screen": "review",
        "art": "cards",
        "layout": "large",
        "words_end": (0.55, 0.365),
    },
    {
        "name": "gece",
        "ground": "navy",
        "title": ["Gece temasıyla", "rahat oku"],
        "mark": "rahat oku",
        "screen": "night",
        "art": "night",
    },
    {
        "name": "ilerleme",
        "ground": "blue",
        "title": ["Günlük hedefini", "adım adım tamamla"],
        "mark": "Günlük hedefini",
        "screen": "progress",
        "whole": True,
        "art": "calendar",
        "layout": "large",
        "words_end": (0.57, 0.27),
    },
]

BANNER = {"title": ["Hikâyelerle", "İngilizce"], "mark": "Hikâyelerle", "badge": "Dinle, oku, anla", "art": "world"}
