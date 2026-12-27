"""O elenco: 24 adultos. age 0.5 = 25 anos, 0.75 = 55, 0.9 = 78. race = quanto de tracos asiaticos, europeus e africanos.
hair None = cabeca raspada ou calva (bald). suit/shoes/hair/brows sao nomes dos pacotes CC0 do MakeHuman."""
P = lambda sex, age, weight, height, race, suit, shoes, hair, color, brows=1, eye="brown", **k: dict(sex=sex, age=age, weight=weight, height=height, race=race, suit=suit, shoes=shoes, hair=hair, color=color, brows=brows, eye=eye, **k)
A, C, N = (1, 0, 0), (0, 1, 0), (0, 0, 1)
CAST = {
    "p00": P("f", .88, .62, .42, C, "female_elegantsuit01", "shoes03", "ponytail01", "a9aca8", 6, "blue"),
    "p01": P("m", .70, .86, .52, C, "male_casualsuit05", "shoes01", "short02", "4a4540", 9, "grey", face={"head/head-fat-incr": .5}),
    "p02": P("f", .56, .45, .52, (.2, .6, .2), "male_casualsuit05", "shoes05", "bob01", "3a302a", 3),
    "p03": P("f", .83, .55, .40, (.1, .9, 0), "female_elegantsuit01", "shoes04", "bob02", "a19f9a", 10, "green"),
    "p04": P("f", .92, .70, .36, A, "female_elegantsuit01", "shoes03", "short03", "bdbfbb", 7),
    "p05": P("f", .80, .74, .45, (0, .4, .6), "male_casualsuit03", "shoes02", "afro01", "7d7d79", 5),
    "p06": P("m", .60, .78, .58, (.2, .2, .6), "male_casualsuit03", "shoes04", "short01", "2b2724", 8),
    "p07": P("m", .86, .72, .48, C, "male_casualsuit01", "shoes01", None, "8a8a86", 12, "blue", bald=True),
    "p08": P("m", .64, .80, .55, N, "male_worksuit01", "shoes03", None, "2b2623", 4),
    "p09": P("m", .68, .60, .60, (.8, .2, 0), "male_casualsuit05", "shoes02", "short04", "35302c", 2),
    "p10": P("f", .53, .42, .55, A, "male_casualsuit06", "shoes05", "ponytail01", "221f1d", 5),
    "p11": P("f", .58, .52, .50, N, "male_casualsuit03", "shoes06", "afro01", "2a2421", 3),
    "p12": P("f", .55, .47, .58, C, "female_elegantsuit01", "shoes04", "long01", "6b5642", 1, "lightblue"),
    "p13": P("f", .66, .58, .44, (.7, .3, 0), "male_casualsuit02", "shoes06", "bob01", "2e2a28", 11),
    "p14": P("m", .54, .38, .62, C, "male_casualsuit02", "shoes05", "short02", "6a5540", 4, "green"),
    "p15": P("m", .62, .58, .64, N, "male_elegantsuit01", "shoes03", None, "1f1b19", 9, muscle=.65),
    "p16": P("f", .61, .48, .63, (0, .5, .5), "male_worksuit01", "shoes02", "braid01", "332822", 2),
    "p17": P("f", .85, .40, .47, C, "male_casualsuit05", "shoes01", "short03", "9da09d", 6, "grey"),
    "p18": P("f", .63, .68, .38, (.3, .2, .5), "male_casualsuit02", "shoes04", "braid01", "2f2622", 8),
    "p19": P("m", .82, .36, .57, (.2, .8, 0), "male_elegantsuit01", "shoes01", "short01", "8b8781", 12, "bluegreen"),
    "p20": P("m", .57, .55, .53, (.3, 0, .7), "male_casualsuit06", "shoes06", None, "231f1d", 1, muscle=.62),
    "p21": P("m", .52, .50, .60, A, "male_casualsuit04", "shoes05", "short04", "26221f", 10),
    "p22": P("f", .76, .50, .60, (.1, .7, .2), "female_elegantsuit01", "shoes03", "long01", "7b7a76", 9, "green"),
    "p23": P("m", .73, .66, .41, (.4, .5, .1), "male_worksuit01", "shoes02", None, "6a645d", 3, "brownlight", bald=True),
}
# tracos sorteados por pessoa; * = os dois lados
FACE = ["nose/nose-hump-incr", "nose/nose-hump-decr", "nose/nose-scale-horiz-incr", "nose/nose-scale-vert-incr", "nose/nose-point-up", "nose/nose-point-down", "nose/nose-volume-incr", "chin/chin-width-incr", "chin/chin-width-decr",
        "chin/chin-height-incr", "chin/chin-height-decr", "chin/chin-prominent-incr", "chin/chin-triangle", "head/head-oval", "head/head-round", "head/head-rectangular", "head/head-square", "head/head-diamond", "head/head-scale-vert-incr",
        "mouth/mouth-scale-horiz-incr", "mouth/mouth-scale-horiz-decr", "mouth/mouth-lowerlip-volume-incr", "mouth/mouth-upperlip-volume-decr", "mouth/mouth-angles-down", "*cheek".replace("*", "cheek/*") + "-bones-incr",
        "cheek/*cheek-volume-decr", "cheek/*cheek-volume-incr", "eyes/*eye-corner2-down", "eyes/*eye-corner2-up", "eyes/*eye-bag-incr", "eyes/*eye-scale-decr", "eyes/*eye-scale-incr", "ears/*ear-scale-incr", "ears/*ear-wing-incr", "forehead/forehead-trans-forward"]
