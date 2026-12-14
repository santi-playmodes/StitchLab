# StitchLab

**Generative machine embroidery, from drawing to thread.** StitchLab turns SVG drawings, pictures and its own pattern makers into embroidery files for a home machine (made for the **Janome Memory Craft 550E**, writes **JEF** and **DST**). It is a [Processing](https://processing.org) sketch with an interface in Catalan and English, made to be understood by people who are not embroidery experts.

![StitchLab: the flowers example open, with its notes](docs/img/interface.jpg)

## What it does

- **Fills:** tatami (straight, curved or textured rows), contour, satin, cross stitch, hatching (parallel, cross, concentric, spiral, flow field, scribble), meander, space-filling curve, scattered strokes, motifs, floral vine, flowing **fur**, **long & short shading** (thread painting), radial fans, repeating tiles, guided lines, and four pattern fills: **pebbles, sashiko (hitomezashi), scales (seigaiha) and Truchet**.
- **Lines:** running (single, triple, quintuple), satin columns, and 16 hand-embroidery styles: backstitch, stem, chain, French knots, hairy, herringbone, feather, double running, dashed, zigzag, blanket, cross-stitch line, fly, scallops, wave and diamonds.
- **Gradients** between two threads (feather, line mix, overlay, dither, density layers), **3D puff** and raised satin, **appliqué**, photo satin bars.
- **Per shape, per layer or for the whole design:** every setting can apply to the selected shapes, a layer or everything. Stitch direction can follow each shape.
- **Big pieces:** a **tapestry of any size** is cut into hoop-sized parts with toothed seams and registration crosses (one cloth) or as separate panels, with a map and a worksheet per part.
- **Saving time at the machine:** a simplification slider, and **fewer thread cuts** (the needle travels hidden under stitches sewn later).
- **Checks before you sew:** every export is read back and checked against the machine's limits (hoop field, 200,000 stitches, longest stitch, tiny stitches); a printable 1:1 worksheet; a **calibration sample** that suggests density and pull compensation from what you measure on your own cloth.

## Examples

All 36 examples open from the **EXAMPLES ▾** button. Each one explains itself (what it shows, where to look, what to try) on its **1 DESIGN > NOTES** page. Click a picture to see the project file.

### Stitches and textures

<table>
  <tr>
    <td align="center" width="33%"><a href="examples/18_flowers_long_and_short.stitchlab"><img src="docs/img/18_flowers_long_and_short.jpg" width="250" alt="Flowers in long & short"></a><br><sub><b>18</b> · Flowers in long & short</sub></td>
    <td align="center" width="33%"><a href="examples/19_flowers_fur_and_chain.stitchlab"><img src="docs/img/19_flowers_fur_and_chain.jpg" width="250" alt="Furry flowers and chain stitch"></a><br><sub><b>19</b> · Furry flowers and chain stitch</sub></td>
    <td align="center" width="33%"><a href="examples/35_pebbles_sashiko_scales_truchet.stitchlab"><img src="docs/img/35_pebbles_sashiko_scales_truchet.jpg" width="250" alt="Pebbles, sashiko, scales and Truchet"></a><br><sub><b>35</b> · Pebbles, sashiko, scales and Truchet</sub></td>
  </tr>
  <tr>
    <td align="center" width="33%"><a href="examples/36_all_line_styles.stitchlab"><img src="docs/img/36_all_line_styles.jpg" width="250" alt="All line styles"></a><br><sub><b>36</b> · All line styles</sub></td>
    <td align="center" width="33%"><a href="examples/26_motif_and_floral_fills.stitchlab"><img src="docs/img/26_motif_and_floral_fills.jpg" width="250" alt="Motif and floral fills"></a><br><sub><b>26</b> · Motif and floral fills</sub></td>
    <td align="center" width="33%"><a href="examples/33_tatami_card.stitchlab"><img src="docs/img/33_tatami_card.jpg" width="250" alt="Tatami calibration"></a><br><sub><b>33</b> · Tatami calibration</sub></td>
  </tr>
  <tr>
    <td align="center" width="33%"><a href="examples/28_radial_fans.stitchlab"><img src="docs/img/28_radial_fans.jpg" width="250" alt="Radial fans"></a><br><sub><b>28</b> · Radial fans</sub></td>
    <td align="center" width="33%"><a href="examples/29_tile_study.stitchlab"><img src="docs/img/29_tile_study.jpg" width="250" alt="Repeating knots"></a><br><sub><b>29</b> · Repeating knots</sub></td>
    <td align="center" width="33%"><a href="examples/30_guided_lines.stitchlab"><img src="docs/img/30_guided_lines.jpg" width="250" alt="Guided hatching"></a><br><sub><b>30</b> · Guided hatching</sub></td>
  </tr>
  <tr>
    <td align="center" width="33%"><a href="examples/31_turning_satin.stitchlab"><img src="docs/img/31_turning_satin.jpg" width="250" alt="Turning satin"></a><br><sub><b>31</b> · Turning satin</sub></td>
    <td align="center" width="33%"><a href="examples/24_fine_satin_lines.stitchlab"><img src="docs/img/24_fine_satin_lines.jpg" width="250" alt="Fine satin lines"></a><br><sub><b>24</b> · Fine satin lines</sub></td>
    <td align="center" width="33%"><a href="examples/23_hand_embroidery_line_styles.stitchlab"><img src="docs/img/23_hand_embroidery_line_styles.jpg" width="250" alt="Hand-embroidery line styles"></a><br><sub><b>23</b> · Hand-embroidery line styles</sub></td>
  </tr>
</table>

### Gradients and shading

<table>
  <tr>
    <td align="center" width="33%"><a href="examples/03_density_gradient_blob.stitchlab"><img src="docs/img/03_density_gradient_blob.jpg" width="250" alt="Density gradient"></a><br><sub><b>03</b> · Density gradient</sub></td>
    <td align="center" width="33%"><a href="examples/04_hatched_gradient_blob.stitchlab"><img src="docs/img/04_hatched_gradient_blob.jpg" width="250" alt="Hatched gradient"></a><br><sub><b>04</b> · Hatched gradient</sub></td>
    <td align="center" width="33%"><a href="examples/17_scatter_strokes_gradient.stitchlab"><img src="docs/img/17_scatter_strokes_gradient.jpg" width="250" alt="Scatter strokes"></a><br><sub><b>17</b> · Scatter strokes</sub></td>
  </tr>
  <tr>
    <td align="center" width="33%"><a href="examples/02_raised_satin_rings.stitchlab"><img src="docs/img/02_raised_satin_rings.jpg" width="250" alt="Raised satin rings"></a><br><sub><b>02</b> · Raised satin rings</sub></td>
    <td align="center" width="33%"><a href="examples/16_puff_satin_ribbons.stitchlab"><img src="docs/img/16_puff_satin_ribbons.jpg" width="250" alt="3D puff satin ribbons"></a><br><sub><b>16</b> · 3D puff satin ribbons</sub></td>
    <td align="center" width="33%"><a href="examples/01_hatch_sampler.stitchlab"><img src="docs/img/01_hatch_sampler.jpg" width="250" alt="Hatch sampler"></a><br><sub><b>01</b> · Hatch sampler</sub></td>
  </tr>
</table>

### Pattern makers

<table>
  <tr>
    <td align="center" width="33%"><a href="examples/05_woodblock_landscape.stitchlab"><img src="docs/img/05_woodblock_landscape.jpg" width="250" alt="Woodblock landscape"></a><br><sub><b>05</b> · Woodblock landscape</sub></td>
    <td align="center" width="33%"><a href="examples/06_pattern_collage.stitchlab"><img src="docs/img/06_pattern_collage.jpg" width="250" alt="Pattern collage"></a><br><sub><b>06</b> · Pattern collage</sub></td>
    <td align="center" width="33%"><a href="examples/07_ink_and_gold_medallion.stitchlab"><img src="docs/img/07_ink_and_gold_medallion.jpg" width="250" alt="Ink and gold medallion"></a><br><sub><b>07</b> · Ink and gold medallion</sub></td>
  </tr>
  <tr>
    <td align="center" width="33%"><a href="examples/11_tartan.stitchlab"><img src="docs/img/11_tartan.jpg" width="250" alt="Tartan"></a><br><sub><b>11</b> · Tartan</sub></td>
    <td align="center" width="33%"><a href="examples/12_rule_30_sampler.stitchlab"><img src="docs/img/12_rule_30_sampler.jpg" width="250" alt="Cellular automaton (rule 30)"></a><br><sub><b>12</b> · Cellular automaton (rule 30)</sub></td>
    <td align="center" width="33%"><a href="examples/13_plant_curve.stitchlab"><img src="docs/img/13_plant_curve.jpg" width="250" alt="Generated plant"></a><br><sub><b>13</b> · Generated plant</sub></td>
  </tr>
  <tr>
    <td align="center" width="33%"><a href="examples/14_lace_doily.stitchlab"><img src="docs/img/14_lace_doily.jpg" width="250" alt="Lace doily"></a><br><sub><b>14</b> · Lace doily</sub></td>
    <td align="center" width="33%"><a href="examples/32_curved_letters.stitchlab"><img src="docs/img/32_curved_letters.jpg" width="250" alt="Curved lettering"></a><br><sub><b>32</b> · Curved lettering</sub></td>
    <td align="center" width="33%"><a href="examples/10_string_art.stitchlab"><img src="docs/img/10_string_art.jpg" width="250" alt="String art"></a><br><sub><b>10</b> · String art</sub></td>
  </tr>
</table>

### From pictures and drawings

<table>
  <tr>
    <td align="center" width="33%"><a href="examples/08_engraving_from_a_picture.stitchlab"><img src="docs/img/08_engraving_from_a_picture.jpg" width="250" alt="Engraving from a picture"></a><br><sub><b>08</b> · Engraving from a picture</sub></td>
    <td align="center" width="33%"><a href="examples/09_flow_lines_from_a_picture.stitchlab"><img src="docs/img/09_flow_lines_from_a_picture.jpg" width="250" alt="Flow lines from a picture"></a><br><sub><b>09</b> · Flow lines from a picture</sub></td>
    <td align="center" width="33%"><a href="examples/15_svg_feature_tour.stitchlab"><img src="docs/img/15_svg_feature_tour.jpg" width="250" alt="SVG feature tour"></a><br><sub><b>15</b> · SVG feature tour</sub></td>
  </tr>
  <tr>
    <td align="center" width="33%"><a href="examples/20_flowers_outlines_only.stitchlab"><img src="docs/img/20_flowers_outlines_only.jpg" width="250" alt="Outlines only"></a><br><sub><b>20</b> · Outlines only</sub></td>
    <td align="center" width="33%"><a href="examples/27_applique.stitchlab"><img src="docs/img/27_applique.jpg" width="250" alt="Appliqué"></a><br><sub><b>27</b> · Appliqué</sub></td>
  </tr>
</table>

### Big pieces, speed and tuning

<table>
  <tr>
    <td align="center" width="33%"><a href="examples/21_flowers_tapestry_one_cloth.stitchlab"><img src="docs/img/21_flowers_tapestry_one_cloth.jpg" width="250" alt="Tapestry on one cloth"></a><br><sub><b>21</b> · Tapestry on one cloth</sub></td>
    <td align="center" width="33%"><a href="examples/22_flowers_tapestry_panels_turned.stitchlab"><img src="docs/img/22_flowers_tapestry_panels_turned.jpg" width="250" alt="Tapestry in panels, hoop turned"></a><br><sub><b>22</b> · Tapestry in panels, hoop turned</sub></td>
    <td align="center" width="33%"><a href="examples/25_simplified_to_save_time.stitchlab"><img src="docs/img/25_simplified_to_save_time.jpg" width="250" alt="Simplified to save time"></a><br><sub><b>25</b> · Simplified to save time</sub></td>
  </tr>
  <tr>
    <td align="center" width="33%"><a href="examples/34_calibration_sample.stitchlab"><img src="docs/img/34_calibration_sample.jpg" width="250" alt="Calibration sample"></a><br><sub><b>34</b> · Calibration sample</sub></td>
  </tr>
</table>

## Getting started

1. Install [Processing 4](https://processing.org/download) (made with 4.5.7).
2. Open `StitchLab.pde` in Processing and press **Run**.
3. Open an example from **EXAMPLES ▾**, or your own SVG with **OPEN**.
4. Follow the numbered steps in the panel:
   **1 Design**, **2 Threads**, **3 Stitches** (start with **All in one**), **4 Gradients**, **5 Size & place**, **6 Sew**, and **7 Tapestry** when the piece is larger than the hoop.
5. Press **JEF + DST (E)**. Copy the `.jef` to the top folder of a USB stick (16 GB or less) and open it on the machine. The `.dst` is the fallback.

Right-click shapes, colours or the background for quick actions; resting the mouse on any setting explains it.

## Before an important piece

The self-tests check the files (every needle point read back, machine limits), but how a design sews depends on your cloth, thread and stabiliser. Sew **example 34 (calibration sample)** on the cloth and thread of your piece, measure it, type the numbers on the DESIGN page and apply the suggested settings. Then sew a small test of your design.

## Documentation and tests

- [`README.txt`](README.txt) is the full manual: every setting, how each stitch type is built, what is and is not verified.
- Self-test (builds, exports and reads back every example, compares exact and fast geometry, checks translations):
  `processing cli --sketch=<path>/StitchLab --output=<build dir> --force --run selftest`
- Pictures for this page: `--run makethumbs`; example projects: `--run makeexamples`.

## Credits

Made in [Processing](https://processing.org). Polygon offsetting and clipping with [Clipper2-java](https://github.com/micycle1/Clipper2-java) (Boost Software License 1.0), in `code/`.
