# SPDX-License-Identifier: Apache-2.0
"""Generate and validate brand outputs from tokens.json.

Run without arguments to write the generated files. Run with ``--check`` to
verify that recorded contrast figures and generated files are current.
Standard library only.
"""

import argparse
import json
import re
import sys
import textwrap
import zlib
from pathlib import Path

import boot_screen

HERE = Path(__file__).resolve().parent
MINIMUM_LABEL_CONTRAST = 3.0
# WCAG 1.4.11 asks a focus ring for 3:1 against the ground around it.
MINIMUM_FOCUS_CONTRAST = 3.0
# WCAG 1.4.11 asks the same of a drawing that carries information, such as
# a fill that shows how loud the sound is.
MINIMUM_FILL_CONTRAST = 3.0
# A ring that stands out on light grounds fades on Ink, so each ring is
# for its own grounds, named here by their semantic tokens.
FOCUS_GROUNDS = {
    "focus": ("ground", "card"),
    "focus-on-ink": ("dark-ground",),
}
QML_HANDLER_NAME = re.compile(r"^on[A-Z]")
QML_PROPERTY = re.compile(
    r"^\s*(?:readonly\s+)?property\s+\S+\s+(\w+)\s*:", re.MULTILINE
)


class BuildError(Exception):
    """A brand source or generated output failed validation."""


def luminance(hex_color):
    value = hex_color.lstrip("#")
    red, green, blue = (
        int(value[index:index + 2], 16) / 255 for index in (0, 2, 4)
    )

    def linear(channel):
        if channel <= 0.04045:
            return channel / 12.92
        return ((channel + 0.055) / 1.055) ** 2.4

    return (
        0.2126 * linear(red)
        + 0.7152 * linear(green)
        + 0.0722 * linear(blue)
    )


def contrast_ratio(first, second):
    first_luminance = luminance(first)
    second_luminance = luminance(second)
    lighter = max(first_luminance, second_luminance)
    darker = min(first_luminance, second_luminance)
    return (lighter + 0.05) / (darker + 0.05)


def measured_contrast(first, second):
    return round(contrast_ratio(first, second), 2)


def camel(name):
    head, *tail = name.split("-")
    return head + "".join(part.capitalize() for part in tail)


def qml_number(value):
    return format(value, ".12g")


def em_value(value):
    if not value.endswith("em"):
        raise BuildError(f"tracking value must use em: {value}")
    return float(value[:-2])


def qml_property(kind, name, value, comment=None, writable=False):
    if QML_HANDLER_NAME.match(name):
        raise BuildError(f"refusing reserved QML property name: {name}")
    prefix = "property" if writable else "readonly property"
    line = f"    {prefix} {kind} {name}: {value}"
    if comment:
        line += f"  // {comment}"
    return line


def validate_qml_property_names(qml):
    for name in QML_PROPERTY.findall(qml):
        if QML_HANDLER_NAME.match(name):
            raise BuildError(f"refusing reserved QML property name: {name}")


def color_values(tokens):
    return {name: spec["hex"] for name, spec in tokens["color"].items()}


def contrast_pair_colors(tokens, pair_name):
    name = pair_name.split(" (", 1)[0]
    foreground, separator, ground = name.partition("-on-")
    colors = color_values(tokens)
    if not separator or foreground not in colors or ground not in colors:
        raise BuildError(f"invalid contrast pair: {pair_name}")
    return colors[foreground], colors[ground]


def recomputed_contrasts(tokens):
    figures = {}
    for pair_name in tokens["contrast"]:
        foreground, ground = contrast_pair_colors(tokens, pair_name)
        figures[pair_name] = measured_contrast(foreground, ground)
    return figures


def validate_recorded_contrasts(tokens):
    computed = recomputed_contrasts(tokens)
    for pair_name, recorded in tokens["contrast"].items():
        if computed[pair_name] != recorded:
            raise BuildError(
                f"contrast figure differs for {pair_name}: "
                f"recorded {recorded}, measured {computed[pair_name]}"
            )


def label_ground(tokens, label_name):
    return tokens["semantic"]["kind"].get(label_name, label_name)


def label_contrast(tokens, label_name):
    colors = color_values(tokens)
    foreground_name = tokens["semantic"]["on"][label_name]
    ground_name = label_ground(tokens, label_name)
    return contrast_ratio(colors[foreground_name], colors[ground_name])


def validate_label_contrasts(tokens):
    for label_name in tokens["semantic"]["on"]:
        ratio = label_contrast(tokens, label_name)
        if ratio < MINIMUM_LABEL_CONTRAST:
            foreground = tokens["semantic"]["on"][label_name]
            ground = label_ground(tokens, label_name)
            raise BuildError(
                f"label contrast is below 3:1: {foreground}-on-{ground} "
                f"measures {ratio:.2f}:1"
            )


def label_ratio_comment(tokens, label_name):
    return f"{label_contrast(tokens, label_name):.2f}:1"


def focus_contrasts(tokens, ring_name):
    """Each ground a focus ring is for, and the ring's contrast on it."""
    colors = color_values(tokens)
    semantic = tokens["semantic"]
    ring = semantic[ring_name]
    contrasts = []
    for ground_name in FOCUS_GROUNDS[ring_name]:
        ground = semantic[ground_name]
        contrasts.append((ground, contrast_ratio(colors[ring], colors[ground])))
    return contrasts


def validate_focus_contrasts(tokens):
    for ring_name in FOCUS_GROUNDS:
        ring = tokens["semantic"][ring_name]
        for ground, ratio in focus_contrasts(tokens, ring_name):
            if ratio < MINIMUM_FOCUS_CONTRAST:
                raise BuildError(
                    f"focus ring contrast is below 3:1: {ring}-on-{ground} "
                    f"measures {ratio:.2f}:1"
                )


def focus_ratio_comment(tokens, ring_name):
    return ", ".join(
        f"{ratio:.2f}:1 on {ground.capitalize()}"
        for ground, ratio in focus_contrasts(tokens, ring_name)
    )


def faded(foreground, ground, opacity):
    """The colour a screen shows for `foreground` drawn at `opacity` over
    `ground`: each channel blended, then rounded to a whole byte."""

    def channels(hex_color):
        value = hex_color.lstrip("#")
        return [int(value[index:index + 2], 16) for index in (0, 2, 4)]

    blended = (
        round(opacity * top + (1 - opacity) * bottom)
        for top, bottom in zip(channels(foreground), channels(ground))
    )
    return "#" + "".join(f"{channel:02X}" for channel in blended)


def fill_off_contrast(tokens):
    """A fill while what it measures is off, as the volume bar draws a muted
    speaker's level: the label colour for Ink at off-opacity, over Ink."""
    colors = color_values(tokens)
    semantic = tokens["semantic"]
    fill = colors[semantic["on"]["ink"]]
    ground = colors[semantic["dark-ground"]]
    return contrast_ratio(faded(fill, ground, tokens["fill"]["off-opacity"]), ground)


def validate_fill_contrast(tokens):
    ratio = fill_off_contrast(tokens)
    if ratio < MINIMUM_FILL_CONTRAST:
        raise BuildError(
            f"a fill that is off is below 3:1 on Ink: "
            f"{tokens['semantic']['on']['ink']} at {tokens['fill']['off-opacity']} "
            f"measures {ratio:.2f}:1"
        )


def motion_tokens(tokens):
    return {name: value for name, value in tokens["motion"].items() if name != "note"}


def motion_css(tokens):
    return "\n".join(
        f"  --cairn-motion-{name}: {value}ms;"
        for name, value in motion_tokens(tokens).items()
    )


def render_css(tokens):
    colors = color_values(tokens)
    semantic = tokens["semantic"]
    type_tokens = tokens["type"]
    interaction = tokens["interaction"]
    weights = tokens["font"]["weights"]
    return f"""/* Cairn brand tokens — generated from brand/tokens.json; edit that file, not this one.
   Source: docs/brand-guide/Cairn Brand Guide.dc.html (v0.1). */

:root {{
  /* palette */
  --cairn-ink:    {colors['ink']};
  --cairn-fjord:  {colors['fjord']};
  --cairn-sky:    {colors['sky']};
  --cairn-ochre:  {colors['ochre']};
  --cairn-moss:   {colors['moss']};
  --cairn-sand:   {colors['sand']};
  --cairn-paper:  {colors['paper']};
  --cairn-pebble: {colors['pebble']};
  --cairn-line:   {colors['line']};

  /* semantic */
  --cairn-ground:       var(--cairn-{semantic['ground']});
  --cairn-card:         var(--cairn-{semantic['card']});
  --cairn-dark-ground:  var(--cairn-{semantic['dark-ground']});
  --cairn-text:         var(--cairn-{semantic['text']});
  --cairn-link:         var(--cairn-{semantic['link']});
  --cairn-link-on-ink:  var(--cairn-{semantic['link-on-ink']});
  --cairn-selection:    var(--cairn-{semantic['selection']});
  --cairn-focus:        var(--cairn-{semantic['focus']});
  --cairn-focus-on-ink: var(--cairn-{semantic['focus-on-ink']});
  --cairn-focus-width:  {interaction['focus-width']}px;
  --cairn-focus-offset: {interaction['focus-offset']}px;

  /* kind — colour codes what a tile does, never which app it is */
  --cairn-make:        var(--cairn-{semantic['kind']['make']});
  --cairn-practice:    var(--cairn-{semantic['kind']['practice']});
  --cairn-games:       var(--cairn-{semantic['kind']['games']});
  --cairn-machine:     var(--cairn-{semantic['kind']['machine']});
  /* a games tile is a quiet card, so it carries a hairline edge */
  --cairn-games-edge:  var(--cairn-{semantic['edge']['games']});
  --cairn-stroke-hairline: {tokens['stroke']['hairline']}px;
  /* overlay: a box to answer first, and what waits under it */
  --cairn-scrim: var(--cairn-{tokens['overlay']['scrim']});
  --cairn-scrim-opacity: {tokens['overlay']['scrim-opacity']};
  --cairn-covered-opacity: {tokens['overlay']['covered-opacity']};
  --cairn-blur-max: {tokens['overlay']['blur-max']}px;
  /* a fill while what it measures is off, as a muted speaker's level, on Ink */
  --cairn-fill-off-opacity: {tokens['fill']['off-opacity']};  /* {fill_off_contrast(tokens):.2f}:1 */
  /* label colour pairs and their measured contrast ratios */
  --cairn-on-make:     var(--cairn-{semantic['on']['make']});   /* {label_ratio_comment(tokens, 'make')} */
  --cairn-on-practice: var(--cairn-{semantic['on']['practice']});   /* {label_ratio_comment(tokens, 'practice')} */
  --cairn-on-games:    var(--cairn-{semantic['on']['games']});   /* {label_ratio_comment(tokens, 'games')} */
  --cairn-on-machine:  var(--cairn-{semantic['on']['machine']});  /* {label_ratio_comment(tokens, 'machine')} */
  --cairn-on-ink:      var(--cairn-{semantic['on']['ink']});  /* {label_ratio_comment(tokens, 'ink')} */
  --cairn-on-sand:     var(--cairn-{semantic['on']['sand']});   /* {label_ratio_comment(tokens, 'sand')} */
  --cairn-on-paper:    var(--cairn-{semantic['on']['paper']});   /* {label_ratio_comment(tokens, 'paper')} */

  /* type */
  --cairn-font:      "{tokens['font']['family']}", system-ui, sans-serif;
  --cairn-font-mono: "{tokens['font']['family-mono']}", ui-monospace, monospace;
  --cairn-weight-regular: {weights['regular']};
  --cairn-weight-bold:    {weights['bold']};
  --cairn-display-size: {type_tokens['display']['size']}px; --cairn-display-line: {type_tokens['display']['line']}; --cairn-display-tracking: {type_tokens['display']['tracking']};
  --cairn-heading-size: {type_tokens['heading']['size']}px; --cairn-heading-line: {type_tokens['heading']['line']};
  --cairn-body-size:    {type_tokens['body']['size']}px; --cairn-body-line:    {type_tokens['body']['line']};
  --cairn-terminal-size: {type_tokens['terminal']['size']}px; --cairn-terminal-line: {type_tokens['terminal']['line']};
  --cairn-kicker-size:  {type_tokens['kicker']['size']}px; --cairn-kicker-tracking: {type_tokens['kicker']['tracking']};
  --cairn-min-child: {type_tokens['min-child']}px;
  --cairn-min-guardian: {type_tokens['min-guardian']}px;

  /* radius */
  --cairn-radius-sm:       {tokens['radius']['sm']}px;
  --cairn-radius-tile:     {tokens['radius']['tile']}px;
  --cairn-radius-card:     {tokens['radius']['card']}px;
  --cairn-radius-cover:    {tokens['radius']['cover']}px;
  --cairn-radius-terminal: {tokens['radius']['terminal']}px;
  --cairn-radius-pill:     {tokens['radius']['pill']}px;

  /* motion: only to say something true (ADR-0028) */
{motion_css(tokens)}
}}

/* Dark surfaces (terminal, login, boot): the only dark ground is Ink. */
.cairn-on-ink {{
  background: var(--cairn-ink);
  color: var(--cairn-on-ink);
  --cairn-text: var(--cairn-on-ink);
  --cairn-link: var(--cairn-link-on-ink);
}}

/* A ring is drawn on the ground around what it marks. What sits inside an
   Ink surface takes the ring for Ink; the surface's own ring is drawn on
   the page around it, so it keeps the page's. */
.cairn-on-ink > * {{ --cairn-focus: var(--cairn-focus-on-ink); }}

/* Interaction states are themed, never browser defaults. */
:focus-visible {{ outline: var(--cairn-focus-width) solid var(--cairn-focus); outline-offset: var(--cairn-focus-offset); }}
::selection {{ background: var(--cairn-selection); color: var(--cairn-on-sand); }}
"""


def render_qml(tokens):
    semantic = tokens["semantic"]
    type_tokens = tokens["type"]
    interaction = tokens["interaction"]
    weights = tokens["font"]["weights"]
    display_tracking = qml_number(em_value(type_tokens["display"]["tracking"]))
    kicker_tracking = qml_number(em_value(type_tokens["kicker"]["tracking"]))
    lines = [
        "// SPDX-License-Identifier: Apache-2.0",
        "// GENERATED from brand/tokens.json by brand/build.py. Do not edit.",
        "pragma Singleton",
        "import QtQuick",
        "",
        "// Import with `import Cairn.Brand` (QML import path: brand/qml).",
        "QtObject {",
        "    // ---- palette ----",
    ]
    for name, spec in tokens["color"].items():
        lines.append(
            qml_property("color", camel(name), json.dumps(spec["hex"]), spec["role"])
        )
    lines += [
        "",
        "    // ---- semantic: use these in UI, not the palette names ----",
        qml_property("color", "ground", camel(semantic["ground"])),
        qml_property("color", "card", camel(semantic["card"])),
        qml_property("color", "darkGround", camel(semantic["dark-ground"])),
        qml_property("color", "text", camel(semantic["text"])),
        qml_property("color", "link", camel(semantic["link"])),
        qml_property("color", "linkOnInk", camel(semantic["link-on-ink"])),
        qml_property("color", "selection", camel(semantic["selection"])),
        qml_property(
            "color", "focus", camel(semantic["focus"]), focus_ratio_comment(tokens, "focus")
        ),
        qml_property(
            "color",
            "focusOnInk",
            camel(semantic["focus-on-ink"]),
            focus_ratio_comment(tokens, "focus-on-ink"),
        ),
        qml_property("int", "focusWidth", str(interaction["focus-width"])),
        qml_property("int", "focusOffset", str(interaction["focus-offset"])),
        "",
        "    // kind — colour codes what a tile does, never which app it is",
        qml_property("color", "make", camel(semantic["kind"]["make"])),
        qml_property("color", "practice", camel(semantic["kind"]["practice"])),
        qml_property("color", "games", camel(semantic["kind"]["games"])),
        qml_property("color", "machine", camel(semantic["kind"]["machine"])),
        qml_property(
            "color",
            "gamesEdge",
            camel(semantic["edge"]["games"]),
            "a games tile is a quiet card, so it carries a hairline edge",
        ),
        qml_property("int", "strokeHairline", str(tokens["stroke"]["hairline"])),
        qml_property(
            "color",
            "scrim",
            camel(tokens["overlay"]["scrim"]),
            "behind a box that must be answered first, at scrimOpacity",
        ),
        qml_property("real", "scrimOpacity", str(tokens["overlay"]["scrim-opacity"])),
        qml_property(
            "real",
            "coveredOpacity",
            str(tokens["overlay"]["covered-opacity"]),
            "what waits under a cover, also where blur cannot be drawn",
        ),
        qml_property("int", "blurMax", str(tokens["overlay"]["blur-max"])),
        qml_property(
            "real",
            "fillOffOpacity",
            str(tokens["fill"]["off-opacity"]),
            "a fill while what it measures is off, as a muted speaker's: "
            f"{fill_off_contrast(tokens):.2f}:1 on Ink",
        ),
        "    // Label pair comments are measured contrast ratios against each ground.",
    ]
    for label_name, color_name in semantic["on"].items():
        lines.append(
            qml_property(
                "color",
                f"{camel(label_name)}Label",
                camel(color_name),
                label_ratio_comment(tokens, label_name),
            )
        )
    lines += [
        "",
        "    // ---- type ----",
        qml_property("string", "fontFamily", json.dumps(tokens["font"]["family"])),
        qml_property(
            "string", "fontFamilyMono", json.dumps(tokens["font"]["family-mono"])
        ),
        qml_property("int", "weightRegular", str(weights["regular"])),
        qml_property("int", "weightBold", str(weights["bold"])),
        qml_property("real", "textScale", "1.0", writable=True),
        qml_property(
            "real", "displaySize", f"{type_tokens['display']['size']} * textScale"
        ),
        qml_property(
            "real", "displayLineHeight", str(type_tokens["display"]["line"])
        ),
        qml_property(
            "real", "displayLetterSpacing", f"displaySize * {display_tracking}"
        ),
        qml_property(
            "real", "headingSize", f"{type_tokens['heading']['size']} * textScale"
        ),
        qml_property(
            "real", "headingLineHeight", str(type_tokens["heading"]["line"])
        ),
        qml_property("real", "bodySize", f"{type_tokens['body']['size']} * textScale"),
        qml_property(
            "real", "bodyLineHeight", str(type_tokens["body"]["line"])
        ),
        qml_property(
            "real", "terminalSize", f"{type_tokens['terminal']['size']} * textScale"
        ),
        qml_property(
            "real", "terminalLineHeight", str(type_tokens["terminal"]["line"])
        ),
        qml_property(
            "real", "kickerSize", f"{type_tokens['kicker']['size']} * textScale"
        ),
        qml_property(
            "real", "kickerLetterSpacing", f"kickerSize * {kicker_tracking}"
        ),
        qml_property(
            "real",
            "minChild",
            f"{type_tokens['min-child']} * textScale",
            "smallest child-facing text",
        ),
        qml_property(
            "real",
            "minGuardian",
            f"{type_tokens['min-guardian']} * textScale",
            "smallest Guardian/docs text",
        ),
        "",
        "    // ---- radius ----",
    ]
    for name, value in tokens["radius"].items():
        property_name = "radius" + camel(name)[0].upper() + camel(name)[1:]
        lines.append(qml_property("int", property_name, str(value)))
    lines += ["", "    // ---- motion (milliseconds) ----"]
    lines += [
        f"    // {line}"
        for line in textwrap.wrap(tokens["motion"]["note"], width=72)
    ]
    for name, value in motion_tokens(tokens).items():
        property_name = "motion" + camel(name)[0].upper() + camel(name)[1:]
        lines.append(qml_property("int", property_name, str(value)))
    mark = tokens["mark"]
    _, _, mark_width, mark_height = mark["viewBox"].split()
    stones = ", ".join(
        f"[{x}, {y}, {width}, {height}]" for x, y, width, height in mark["stones"]
    )
    lines += [
        "",
        "    // ---- mark: the stones in the units of its viewBox, top stone first ----",
        qml_property("int", "markWidth", mark_width),
        qml_property("int", "markHeight", mark_height),
        qml_property("int", "markStoneRadius", str(mark["rx"])),
        qml_property("var", "markStones", f"[{stones}]", "[x, y, width, height]"),
    ]
    lines += ["}", ""]
    qml = "\n".join(lines)
    validate_qml_property_names(qml)
    return qml


def render_qmldir():
    return """# SPDX-License-Identifier: Apache-2.0
# GENERATED by brand/build.py. Do not edit.
module Cairn.Brand
singleton Tokens 1.0 Tokens.qml
"""


def render_cmake():
    return """# SPDX-License-Identifier: Apache-2.0
# GENERATED by brand/build.py. Do not edit.

set_source_files_properties(Tokens.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

qt_add_qml_module(CairnBrand
    URI Cairn.Brand
    VERSION 1.0
    QML_FILES
        Tokens.qml
)
"""


def render_marks(tokens):
    stones = "".join(
        f'<rect x="{x}" y="{y}" width="{width}" height="{height}" rx="{tokens["mark"]["rx"]}"/>'
        for x, y, width, height in tokens["mark"]["stones"]
    )

    def svg(fill):
        return (
            f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{tokens["mark"]["viewBox"]}" '
            f'width="120" height="110" role="img" aria-label="Cairn"><g fill="{fill}">'
            f"{stones}</g></svg>\n"
        )

    colors = color_values(tokens)
    return {
        Path("mark.svg"): svg(colors["ink"]),
        Path("mark-on-ink.svg"): svg(colors["sand"]),
        Path("mark-currentcolor.svg"): svg("currentColor"),
    }


def icon_view_box(tokens):
    """A square box around the stones with the brand's clear space.

    Icon loaders draw an SVG into a square, so a box that is not square
    would stretch the mark.
    """
    stones = tokens["mark"]["stones"]
    clear_space = stones[-1][3]
    left = min(x for x, _, _, _ in stones) - clear_space
    top = min(y for _, y, _, _ in stones) - clear_space
    right = max(x + width for x, _, width, _ in stones) + clear_space
    bottom = max(y + height for _, y, _, height in stones) + clear_space
    side = max(right - left, bottom - top)
    left -= (side - (right - left)) // 2
    top -= (side - (bottom - top)) // 2
    return left, top, side


def ansi_color(hex_color):
    value = hex_color.lstrip("#")
    red, green, blue = (int(value[index:index + 2], 16) for index in (0, 2, 4))
    return f"0;38;2;{red};{green};{blue}"


def render_image_files(tokens):
    left, top, side = icon_view_box(tokens)
    stones = "".join(
        f'<rect x="{x}" y="{y}" width="{width}" height="{height}" rx="{tokens["mark"]["rx"]}"/>'
        for x, y, width, height in tokens["mark"]["stones"]
    )

    def svg(fill):
        return (
            "<!-- SPDX-License-Identifier: CC-BY-SA-4.0 -->\n"
            f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{left} {top} {side} {side}" '
            f'width="{side}" height="{side}" role="img" aria-label="Cairn"><g fill="{fill}">'
            f"{stones}</g></svg>\n"
        )

    colors = color_values(tokens)
    console = colors[tokens["semantic"]["console"]]
    return {
        Path("image/cairn-logo.svg"): svg(colors["ink"]),
        Path("image/cairn-logo-on-ink.svg"): svg(colors["sand"]),
        Path("image/ansi-color"): ansi_color(console) + "\n",
    }


def render_outputs(tokens):
    outputs = {
        Path("tokens.css"): render_css(tokens),
        Path("qml/Cairn/Brand/Tokens.qml"): render_qml(tokens),
        Path("qml/Cairn/Brand/qmldir"): render_qmldir(),
        Path("qml/Cairn/Brand/CMakeLists.txt"): render_cmake(),
    }
    outputs.update(render_marks(tokens))
    outputs.update(render_image_files(tokens))
    outputs.update(boot_screen.render_boot_screen(tokens))
    return outputs


def output_bytes(contents):
    if isinstance(contents, bytes):
        return contents
    return contents.encode("utf-8")


def write_outputs(outputs):
    for relative_path, contents in outputs.items():
        destination = HERE / relative_path
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(output_bytes(contents))


def same_output(relative_path, existing, expected):
    """Text must match byte for byte; a PNG must hold the same pixels."""
    if relative_path.suffix != ".png":
        return existing == expected
    try:
        return boot_screen.png_image(existing) == boot_screen.png_image(expected)
    except (ValueError, zlib.error):
        return False


def check_outputs(outputs):
    for relative_path, contents in outputs.items():
        destination = HERE / relative_path
        if not destination.exists() or not same_output(
            relative_path, destination.read_bytes(), output_bytes(contents)
        ):
            raise BuildError(f"generated brand output differs: {relative_path}")


def load_tokens():
    return json.loads((HERE / "tokens.json").read_text(encoding="utf-8"))


def validate_tokens(tokens):
    validate_recorded_contrasts(tokens)
    validate_label_contrasts(tokens)
    validate_focus_contrasts(tokens)
    validate_fill_contrast(tokens)


def parse_arguments(argv):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--check",
        action="store_true",
        help="validate tokens and fail if generated files differ",
    )
    return parser.parse_args(argv)


def main(argv=None):
    arguments = parse_arguments(argv)
    try:
        tokens = load_tokens()
        validate_tokens(tokens)
        outputs = render_outputs(tokens)
        if arguments.check:
            check_outputs(outputs)
            print("brand tokens and generated outputs are current")
        else:
            write_outputs(outputs)
            print(
                "wrote CSS, QML module files, 5 SVGs, the console colour "
                "and the boot screen"
            )
    except BuildError as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
