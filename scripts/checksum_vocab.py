#!/usr/bin/env python3
"""Build and audit the SayWhere terminal-checksum vocabularies.

The terminal checksum words must never be confusable with a BIP-39 location
word. Confusable has three independent meanings, and this tool checks each
separately rather than through the single four-letter proxy the draft used:

  written  -- the words are spelled the same, or one is a prefix of the other
              (a dropped or added letter turns one into the other: crow/crowd)
  spoken   -- the words are within one phoneme of each other (stork/story)
  spellable-- the word's spelling can be recovered from hearing it said aloud

A prefix check and a phoneme check are cheap and target the real hazards.
BIP-39's own "first four letters identify a word" rule bundles the two together
and, applied across six Latin-script wordlists, rejects Romance cognates
(cobalt, magenta, alpaca) that are neither a spelling nor a hearing risk.
SayWhere never truncates words -- its decoder does an exact wordlist lookup --
so that rule buys nothing here and costs most of the usable vocabulary.

Usage:
    checksum_vocab.py audit          # score the vocabularies in the drafts
    checksum_vocab.py build          # select fresh vocabularies from the pool
    checksum_vocab.py verify W1,W2   # check an explicit comma-separated list

Data (BIP-39 wordlists, CMU pronouncing dictionary) is downloaded once into
--cache-dir. Pass --offline to fail instead of fetching.
"""

from __future__ import annotations

import argparse
import re
import sys
import unicodedata
import urllib.request
from collections import defaultdict
from pathlib import Path

BIP39_BASE = "https://raw.githubusercontent.com/bitcoin/bips/master/bip-0039"
CMUDICT_URL = "https://raw.githubusercontent.com/cmusphinx/cmudict/master/cmudict.dict"
# OpenSubtitles word frequencies: a *spoken*-language corpus, which is the right
# familiarity signal for words that will be read aloud over a radio.
FREQUENCY_URL = ("https://raw.githubusercontent.com/hermitdave/FrequencyWords"
                 "/master/content/2018/en/en_full.txt")

# The four-letter identity rule only ever applied to Latin-script lists; exact
# disjointness applies to all ten.
LATIN = ["english", "spanish", "french", "italian", "czech", "portuguese"]
NON_LATIN = ["japanese", "korean", "chinese_simplified", "chinese_traditional"]
ALL_LANGS = LATIN + NON_LATIN

# ARPAbet vowel nuclei; one per syllable.
VOWELS = {"AA", "AE", "AH", "AO", "AW", "AY", "EH", "ER", "EY",
          "IH", "IY", "OW", "OY", "UH", "UW"}

# Vowels that reduce when unstressed. A reduced vowel sounds the same whichever
# letter spells it, so a listener cannot tell "alabaster" from "alebaster".
# This, not exotic consonants, is what makes a heard word hard to spell.
REDUCIBLE = {"AH", "IH", "ER"}

# Spellings that cannot be recovered from hearing the word said aloud.
IRREGULAR = [
    ("ough", "ough"), ("augh", "augh"), ("eigh", "eigh"),
    ("gh", "gh"), ("ph", "ph"), ("kn", "kn"), ("wr", "wr"),
    ("gn", "gn"), ("ps", "ps"), ("pn", "pn"),
    ("qu", "qu"), ("eu", "eu"), ("oi", "oi"), ("ae", "ae"),
]

MIN_LEN, MAX_LEN = 4, 8
MIN_SYLLABLES, MAX_SYLLABLES = 2, 3
MIN_PHONEME_DISTANCE = 2
MAX_SILENT_LETTERS = 1
# One reduced vowel is tolerable ("amber"); two makes the word a spelling lottery.
MAX_REDUCED_VOWELS = 1

# A prefix relation is only a hazard when the words differ by a letter or two:
# "crow"/"crowd" and "sea"/"seal" are one slip apart, but nobody turns "emu"
# into "emulsion" by accident.
MAX_PREFIX_DELTA = 2

# The adopted vocabularies. `audit` re-checks these, and the superseded ones, so
# a regression in either is caught by running this file.
CHECKSUM_CRC_32 = """amber ruby scarlet emerald burgundy crimson lilac indigo penguin starling
walrus chipmunk platypus standard statue rascal mustard hamlet reactor shaman spectrum sonar
relic tactic pilgrim triad orchid tuxedo outpost pendant hermit surplus""".split()
# 31 words: the additive checksum reduces modulo the prime 31.
CHECKSUM_ADD_31 = """chestnut hemlock sycamore poplar jasper bedrock garnet mantis shipyard
pretzel fathom stampede tantrum plankton sawdust tapestry stardust tempest gambit octave
tarmac tinder poncho tremor helix stigma remnant nutmeg anvil cadence trinket""".split()

# Superseded, kept so `audit` shows what was wrong with them.
DRAFT_01_CRC = """red amber khaki teal cyan purple maroon scarlet crimson white gray slate
mauve lilac magenta beige bear crow emu heron jay lark moose newt orca owl quail seal
squid stork toad wren""".split()
DRAFT_02_CRC = """jade amber khaki teal ruby mint azure onyx saffron white gray slate pewter
lilac fawn beige bear swan emu robin jay lark moose newt otter owl quail seal gecko puffin
toad wren""".split()
DRAFT_02_ADD = """acacia banyan baobab birch cedar cypress ebony elm hawthorn hazel hemlock
larch redwood rowan sycamore teak agate basalt bluff cairn cinder cobble flint geode gypsum
jasper nugget obsidian pebble pumice pyrite sapphire""".split()

# Curated candidate pool for `build`, grouped so the field card stays memorable.
POOL: dict[str, str] = {
    "colour": """amber ruby azure onyx saffron pewter lilac auburn lavender turquoise
        tangerine crimson indigo emerald scarlet magenta cobalt maroon violet ochre
        burgundy vermilion chartreuse periwinkle""",
    "animal": """puffin walrus penguin mongoose wombat chipmunk ocelot albatross armadillo
        porcupine platypus flamingo pelican gazelle badger raccoon hedgehog kangaroo
        alpaca gibbon marmot meerkat wolverine bobcat gopher muskrat caribou wallaby
        capybara mandrill macaque lemming hamster kestrel cormorant osprey skylark
        pheasant mallard partridge starling""",
    "tree": """acacia cypress hemlock sycamore redwood mahogany hawthorn hazel eucalyptus
        poplar sequoia boxwood dogwood hickory juniper magnolia chestnut willow myrtle
        laurel tamarind sandalwood tamarack ironwood basswood hornbeam buckeye catalpa
        butternut""",
    "stone": """obsidian sapphire gypsum jasper pyrite pumice feldspar amethyst hematite
        dolomite limestone alabaster granite malachite moonstone cinnabar azurite
        peridot olivine spinel soapstone sandstone travertine serpentine rhodonite
        apatite calcite galena magnetite topaz garnet flintstone bedrock""",
    "thing": """anvil bucket cactus canvas cobweb compass cottage cricket donkey falcon
        harbor helmet hornet lantern mustard napkin pigment sandal satchel saucer
        scarab tandem tinder tractor trumpet turban turnip wigwam yogurt beacon
        cadence cargo cavern chimney cobalt comet cutlass dagger damper dipper
        ember fabric fathom ferment fossil gadget gallop gambit hamlet harvest
        hazard helix hermit hobbit index ingot inlet insect jargon kayak lagoon
        lentil locket lumber magnet mammoth mantis marble marlin mascot mentor
        mermaid meteor mildew mineral minnow monsoon morsel mosaic mudflat nectar
        nomad nostril nugget nutmeg obelisk octave orchid outpost oyster paddock
        pagoda pamphlet panther parsnip pastel pelt pendant pennant pigeon pilgrim
        pincer pippin pistol piston pivot placard plankton plaza plinth pollen
        poncho portal poster prairie pretzel prism pulpit pulsar pumpkin puzzle
        pylon pyramid quiver radar rampart ranger rascal ravine reactor reagent
        rebar recess redact reflex regent relay relic remnant rental replica
        reptile rescue reservoir resin retina revolt rhombus ribbon rivet roster
        rotor rubble rudder runic rustic saddle sardine sawdust scaffold scallop
        scepter schooner scorpion scrapyard sculpin seaport sediment sentinel
        sequin serpent servo shackle shaman shamrock shanty sherbet shingle
        shipyard shrapnel shutter sickle sidecar signal silo siren sonar spectrum
        spigot spindle spiral splendor sprocket squadron stadium stalactite
        stallion stampede stanchion standard stanza stardust station statue stencil
        stepson stigma stipend stirrup stockade stopwatch strata stratum stucco
        stylus subplot subsoil subway sultan summit sundial sunspot surplus swivel
        symbol syntax syrup tabby tablet tactic tadpole talon tandoor tannin
        tantrum tapestry tarmac tarpon tassel tavern tempest tempo tendon tendril
        tenon termite terrace terrain thicket thimble thorax threshold thrifty
        thruster thunder ticket tinder tinsel titan toffee toga token tollgate
        tomb tonic topaz topsoil torch torpedo torrent totem tourist towel tracker
        tractor traffic trailer trawler treadle trellis tremor trencher triad
        tribute trident trinket triumph trombone trophy tropic trousers trowel
        truffle trumpet trundle tundra tungsten turbine turmoil turnkey turret
        tusk tussock tutor tuxedo twilight typhoon"""}


# ---------------------------------------------------------------- data loading

def _fetch(url: str, dest: Path, offline: bool) -> Path:
    if dest.exists():
        return dest
    if offline:
        sys.exit(f"missing {dest} and --offline was given; fetch {url}")
    dest.parent.mkdir(parents=True, exist_ok=True)
    sys.stderr.write(f"fetching {url}\n")
    with urllib.request.urlopen(url, timeout=60) as r:
        dest.write_bytes(r.read())
    return dest


def load_wordlists(cache: Path, offline: bool) -> dict[str, list[str]]:
    out = {}
    for lang in ALL_LANGS:
        p = _fetch(f"{BIP39_BASE}/{lang}.txt", cache / f"{lang}.txt", offline)
        out[lang] = [l.strip() for l in p.read_text("utf-8").splitlines() if l.strip()]
    return out


def load_pronunciations(cache: Path, offline: bool):
    """Return (stressless, stressed) pronunciation maps.

    Stressless phones drive distance comparisons; stress digits are kept
    separately because vowel reduction -- and so spellability -- depends on them.
    """
    p = _fetch(CMUDICT_URL, cache / "cmudict.dict", offline)
    pron: dict[str, list[tuple[str, ...]]] = defaultdict(list)
    stressed: dict[str, list[tuple[str, ...]]] = defaultdict(list)
    for line in p.read_text("utf-8").splitlines():
        line = line.split("#")[0].strip()
        if not line:
            continue
        parts = line.split()
        word = re.sub(r"\(\d+\)$", "", parts[0])
        raw = tuple(parts[1:])
        if raw:
            pron[word].append(tuple(re.sub(r"\d", "", ph) for ph in raw))
            stressed[word].append(raw)
    return pron, stressed


def load_frequency(cache: Path, offline: bool) -> dict[str, float]:
    """Word -> occurrences per million tokens of spoken English."""
    p = _fetch(FREQUENCY_URL, cache / "en_full.txt", offline)
    counts: dict[str, int] = {}
    for line in p.read_text("utf-8").splitlines():
        parts = line.split()
        if len(parts) == 2 and parts[0].isalpha():
            counts[parts[0]] = int(parts[1])
    total = sum(counts.values())
    return {w: n / total * 1e6 for w, n in counts.items()}


def deaccent(s: str) -> str:
    return "".join(c for c in unicodedata.normalize("NFD", s)
                   if not unicodedata.combining(c)).lower()


# ------------------------------------------------------------------- distances

def levenshtein(a, b, cap: int | None = None) -> int:
    if cap is not None and abs(len(a) - len(b)) > cap:
        return cap + 1
    prev = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        cur = [i] + [0] * len(b)
        for j, y in enumerate(b, 1):
            cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x != y))
        prev = cur
    return prev[len(b)]


class Phonetics:
    def __init__(self, pron, stressed):
        self.pron = pron
        self.stressed = stressed

    def known(self, w: str) -> bool:
        return w in self.pron

    def syllables(self, w: str) -> int:
        return min(sum(1 for ph in p if ph in VOWELS) for p in self.pron[w])

    def silent_letters(self, w: str) -> int:
        return len(w) - max(len(p) for p in self.pron[w])

    def reduced_vowels(self, w: str) -> int:
        """Count unstressed reducible vowels: each is an ambiguous vowel letter."""
        best = 99
        for p in self.stressed[w]:
            n = sum(1 for ph in p
                    if ph.endswith("0") and re.sub(r"\d", "", ph) in REDUCIBLE)
            best = min(best, n)
        return best

    def distance(self, w: str, v: str, cap: int | None = None) -> int:
        return min(levenshtein(a, b, cap) for a in self.pron[w] for b in self.pron[v])

    def min_distance_to(self, w: str, corpus: list[str], cap: int = 1) -> tuple[int, list[str]]:
        """Smallest phoneme distance from w to any word in corpus, with witnesses."""
        best, hits = 99, []
        for v in corpus:
            d = self.distance(w, v, cap=cap)
            if d < best:
                best, hits = d, [v]
            elif d == best and len(hits) < 6:
                hits.append(v)
        return best, hits


# ----------------------------------------------------------------------- rules

class Rules:
    """Each check returns None when the word passes, else a reason string."""

    def __init__(self, wordlists, phon: Phonetics, four_letter_langs: list[str] | None,
                 freq: dict[str, float] | None = None, min_freq: float = 0.0):
        self.phon = phon
        self.freq = freq or {}
        self.min_freq = min_freq
        self.english = [w for w in wordlists["english"] if phon.known(w)]
        self.exact: dict[str, str] = {}
        for lang in ALL_LANGS:
            for w in wordlists[lang]:
                self.exact.setdefault(w, lang)
                self.exact.setdefault(deaccent(w), lang)
        # every location word, deaccented, for the prefix test
        self.all_words = [(deaccent(w), lang)
                          for lang in ALL_LANGS for w in wordlists[lang]]
        self.four_letter_langs = four_letter_langs or []
        self.four_letter_keys: dict[str, tuple[str, str]] = {}
        for lang in self.four_letter_langs:
            for w in wordlists[lang]:
                self.four_letter_keys.setdefault(deaccent(w)[:4], (lang, w))

    def format(self, w):
        if not (MIN_LEN <= len(w) <= MAX_LEN and w.isalpha() and w.islower() and w.isascii()):
            return f"format: must be {MIN_LEN}-{MAX_LEN} lowercase ascii letters"
        return None

    def pronounceable(self, w):
        return None if self.phon.known(w) else "no CMU pronunciation; cannot verify"

    def exact_disjoint(self, w):
        if w in self.exact:
            return f"exact match: BIP-39 {self.exact[w]}"
        return None

    def prefix_disjoint(self, w):
        """Written hazard: dropping or adding a letter or two turns one into the other."""
        for loc, lang in self.all_words:
            if loc == w or abs(len(loc) - len(w)) > MAX_PREFIX_DELTA:
                continue
            if loc.startswith(w) or w.startswith(loc):
                return f"{'+' if len(loc) > len(w) else '-'}{abs(len(loc)-len(w))} letters from BIP-39 {lang} '{loc}'"
        return None

    def four_letter(self, w):
        """BIP-39's truncation rule. Optional: SayWhere never truncates."""
        hit = self.four_letter_keys.get(w[:4])
        if hit:
            return f"four-letter key '{w[:4]}' == {hit[0]} '{hit[1]}'"
        return None

    def audible(self, w):
        """Spoken hazard: within one phoneme of a location word."""
        d, hits = self.phon.min_distance_to(w, self.english, cap=MIN_PHONEME_DISTANCE - 1)
        if d < MIN_PHONEME_DISTANCE:
            kind = "homophone of" if d == 0 else "1 phoneme from"
            return f"{kind} BIP-39 {', '.join(sorted(set(hits))[:4])}"
        return None

    def syllables(self, w):
        n = self.phon.syllables(w)
        if n < MIN_SYLLABLES:
            return f"{n} syllable; single-syllable words are fragile over radio"
        if n > MAX_SYLLABLES:
            return f"{n} syllables; long words are mis-spelled and mis-heard"
        return None

    def spellable(self, w):
        for pat, label in IRREGULAR:
            if pat in w:
                return f"ambiguous letter group '{label}'"
        if re.search(r"(.)\1", w):
            return f"doubled letter '{re.search(r'(.)\1', w).group()}'"
        silent = self.phon.silent_letters(w)
        if silent > MAX_SILENT_LETTERS:
            return f"{silent} silent letters; spelling not recoverable from sound"
        reduced = self.phon.reduced_vowels(w)
        if reduced > MAX_REDUCED_VOWELS:
            return f"{reduced} unstressed reduced vowels; ambiguous vowel letters"
        return None

    def familiar(self, w):
        """A word nobody knows cannot be spelled or recalled, however regular it is."""
        if not self.freq:
            return None
        f = self.freq.get(w, 0.0)
        if f < self.min_freq:
            return f"{f:.2f} per-million in spoken English; below {self.min_freq:.2f}"
        return None

    def rank(self, w) -> float:
        return self.freq.get(w, 0.0)

    def check(self, w, skip=()):
        for name in ("format", "pronounceable", "exact_disjoint", "prefix_disjoint",
                     "four_letter", "audible", "syllables", "spellable", "familiar"):
            if name in skip:
                continue
            if name == "four_letter" and not self.four_letter_langs:
                continue
            reason = getattr(self, name)(w)
            if reason:
                return name, reason
        return None, None


def mutually_safe(w, chosen, rules: Rules) -> str | None:
    """Checksum words must also be distinguishable from each other."""
    for v in chosen:
        if v == w:
            return f"duplicate of '{v}'"
        if v.startswith(w) or w.startswith(v):
            return f"prefix collision with '{v}'"
        if rules.phon.distance(w, v, cap=MIN_PHONEME_DISTANCE - 1) < MIN_PHONEME_DISTANCE:
            return f"within 1 phoneme of '{v}'"
    return None


# --------------------------------------------------------------------- actions

def cmd_audit(rules: Rules, strict: Rules):
    sets = [("ADOPTED CHECKSUM_CRC_32", CHECKSUM_CRC_32),
            ("ADOPTED CHECKSUM_ADD_31", CHECKSUM_ADD_31),
            ("superseded draft-01 CRC_32", DRAFT_01_CRC),
            ("superseded draft-02 CRC_32", DRAFT_02_CRC),
            ("superseded draft-02 ADD_32", DRAFT_02_ADD)]
    print("AUDIT of checksum vocabularies")
    print(f"(spoken rule: phoneme distance >= {MIN_PHONEME_DISTANCE} from every BIP-39 English word)\n")
    for name, vocab in sets:
        bad = []
        for w in vocab:
            if not rules.phon.known(w):
                bad.append((w, "unverifiable", "no CMU pronunciation"))
                continue
            r = rules.audible(w)
            if r:
                bad.append((w, "spoken", r))
        pre = [(w, "written", rules.prefix_disjoint(w)) for w in vocab
               if rules.prefix_disjoint(w)]
        print(f"{name}: {len(bad)}/{len(vocab)} fail the spoken rule, "
              f"{len(pre)}/{len(vocab)} fail the written (prefix) rule")
        for w, _, reason in sorted(bad)[:8]:
            print(f"    {w:9} {reason}")
        if len(bad) > 8:
            print(f"    ... and {len(bad) - 8} more")
        for w, _, reason in pre:
            print(f"    {w:9} {reason}")
        print()


def cmd_build(rules: Rules, want=32, show_rejects=False):
    """Fill each 32-word set from its themed categories, topping up from `thing`."""
    groups = {"CRC": ["colour", "animal", "thing"],
              "ADD": ["tree", "stone", "thing"]}
    chosen: list[str] = []
    sets: dict[str, list[str]] = {}
    rejected: list[tuple[str, str, str]] = []

    print("BUILD under the split rules")
    print("  written : exact-disjoint from 10 wordlists; not a prefix of one (+/-2 letters)")
    print(f"  spoken  : phoneme distance >= {MIN_PHONEME_DISTANCE}; {MIN_SYLLABLES}-{MAX_SYLLABLES} syllables")
    print(f"  spelling: {MIN_LEN}-{MAX_LEN} letters; no doubled letters; no ambiguous letter groups;")
    print(f"            <= {MAX_SILENT_LETTERS} silent letter; <= {MAX_REDUCED_VOWELS} unstressed reduced vowel")
    print(f"  four-letter rule: {'ON (' + ','.join(rules.four_letter_langs) + ')' if rules.four_letter_langs else 'OFF'}\n")

    for setname, cats in groups.items():
        picked: list[str] = []
        for cat in cats:
            # Most familiar first, so the common words win the mutual-distance
            # contest against their rarer near-neighbours.
            candidates = sorted(dict.fromkeys(POOL[cat].split()),
                                key=rules.rank, reverse=True)
            for w in candidates:
                if len(picked) == want:
                    break
                if w in chosen:
                    continue
                rule, reason = rules.check(w)
                if not rule:
                    clash = mutually_safe(w, chosen, rules)
                    rule, reason = ("mutual", clash) if clash else (None, None)
                if rule:
                    rejected.append((w, rule, reason))
                    continue
                picked.append(w)
                chosen.append(w)
        sets[setname] = picked
        status = "ok" if len(picked) == want else f"SHORT by {want - len(picked)}"
        print(f"CHECKSUM_{setname}_32 ({len(picked)}/{want}) [{status}]:")
        for i in range(0, len(picked), 8):
            print("    " + ", ".join(picked[i:i + 8]))
        print()

    if show_rejects:
        print("rejections (first 40):")
        seen = set()
        for w, rule, reason in rejected:
            if w in seen:
                continue
            seen.add(w)
            if len(seen) > 40:
                break
            print(f"   {w:12} [{rule}] {reason}")
    return sets


def cmd_verify(rules: Rules, words: list[str]):
    chosen: list[str] = []
    ok = True
    for w in words:
        rule, reason = rules.check(w)
        if rule is None:
            clash = mutually_safe(w, chosen, rules)
            if clash:
                rule, reason = "mutual", clash
        if rule:
            ok = False
            print(f"  FAIL {w:12} [{rule}] {reason}")
        else:
            print(f"  ok   {w}")
            chosen.append(w)
    print(f"\n{'ALL PASS' if ok else 'FAILURES PRESENT'} ({len(chosen)}/{len(words)})")
    return ok


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=["audit", "build", "verify"])
    ap.add_argument("words", nargs="?", help="comma-separated list, for `verify`")
    ap.add_argument("--cache-dir", type=Path,
                    default=Path(__file__).parent / ".vocab-cache")
    ap.add_argument("--offline", action="store_true")
    ap.add_argument("--show-rejects", action="store_true")
    ap.add_argument("--min-freq", type=float, default=0.5,
                    help="minimum occurrences per million in spoken English (default 0.5)")
    ap.add_argument("--four-letter", default="none",
                    help="'none', 'english', or 'latin': scope of BIP-39's "
                         "four-letter truncation rule (default: none)")
    args = ap.parse_args()

    wordlists = load_wordlists(args.cache_dir, args.offline)
    pron, stressed = load_pronunciations(args.cache_dir, args.offline)
    phon = Phonetics(pron, stressed)
    freq = load_frequency(args.cache_dir, args.offline)
    scope = {"none": [], "english": ["english"], "latin": LATIN}[args.four_letter]
    rules = Rules(wordlists, phon, scope, freq, args.min_freq)
    strict = Rules(wordlists, phon, LATIN, freq, args.min_freq)

    if args.command == "audit":
        cmd_audit(rules, strict)
    elif args.command == "build":
        cmd_build(rules, show_rejects=args.show_rejects)
    else:
        if not args.words:
            sys.exit("verify needs a comma-separated word list")
        sys.exit(0 if cmd_verify(rules, [w.strip() for w in args.words.split(",")]) else 1)


if __name__ == "__main__":
    main()
