# Campanha do Khairo

F5 abre a preparação. A campanha começa com Názuri, irmão de Khairo, na academia. No torneio, Khairo enfrenta Varkai, Tazume, Zairen e Odrak. A campanha termina na revanche entre os irmãos. Em combate, **1**, **2** e **3** ativam as técnicas dos espaços correspondentes.

Cada primeira vitória no torneio dá 100 XP, um nível e um ponto de treino, e abre a aula da técnica do rival. A academia aceita um ponto para ganhar 5 de vida, 5 de estamina ou reduzir em 1 o custo de uma técnica equipada. O terceiro espaço abre no nível 4. O progresso é salvo em `user://campaign.json` após avanço, aprendizado, mudança de equipamento ou gasto de ponto.

Khairo usa quadros de corpo inteiro em guarda, defesa e reações, com a mesma apresentação por atlas dos rivais. A caminhada deforma o quadro de guarda com o mesmo sistema de passada. Os golpes continuam usando suas sequências dedicadas.

## Treinador

Use **Visitar treinador** na preparação ou **Esc** durante uma luta. A academia pausa o duelo da campanha até você escolher **Retomar luta**.

- **Fundamentos de combate** tem oito exercícios. Khairo começa com o jab em **Z**, o direto em **V** e o cruzado de curta distância em **B**. Os três socos têm botões na arena. A aula também ensina o chute em pé, o soco agachado, o chute e o soco aéreos e a defesa. A vitória contra Varkai abre a aula do **Cruzado Curto**, uma versão mais forte que pode ser equipada em um espaço de técnica.
- **Aula de técnica** equipa o golpe na tecla **1** durante a sessão. Acerte duas vezes para aprender. Nas aulas de avanço e retirada, complete dois deslocamentos em espaço livre.
- **Clinch** ensina a agarrar de perto com **H** e a pressionar **H** repetidamente para vencer a disputa, tanto iniciando quanto sendo agarrado. O jogador pode selecionar uma joelhada equipada durante a disputa para usá-la se vencer e tiver estamina.
- **Mano a mano** é um duelo normal contra o Treinador com o repertório equipado. O resultado da luta livre não muda o progresso da campanha.

No mano a mano, o Treinador pode dar um passo para trás e esquivar quando percebe a preparação de um ataque. A esquiva consome estamina e tem uma janela breve que evita dano. A recuperação fica aberta a uma punição. Quando recebe um golpe, ele usa quadros de impacto e recuperação próprios para soco, chute, ataque baixo e ataque aéreo.

O nome e os golpes do Treinador ficam na ficha `data/characters/treinador.tres`. A pose de espera e o retrato vêm de `img khairo/trainer/treinador_atlas.png`. O avanço e o recuo têm quatro quadros próprios cada, em `treinador_avanco.png` e `treinador_recuo.png`. A passada acompanha a distância realmente percorrida, e o pé termina de apoiar antes da volta à guarda. As poses de contato coincidem com a fase ativa e a defesa reage ao bloqueio. As imagens foram criadas com o ImageGen integrado.

### Repertório e estilos

| Etapa concluída | Aulas liberadas |
| --- | --- |
| Prólogo com Názuri | Retirada Curta e Direto de Interceptação |
| Duelo com Varkai | Cruzado Curto, Avanço de Pressão e Sequência de Pressão |
| Duelo com Tazume | Chute de Interceptação e Circular ao Corpo |
| Semifinal com Zairen | Cotovelo de Entrada, Cotovelada Horizontal e Cotovelada Ascendente |
| Final com Odrak | Joelhada de Pressão, Joelhada de Entrada e Joelhada ao Tronco |

A vitória sobre Zairen na semifinal libera Resposta na Brecha para os slots. A vitória sobre Názuri na revanche libera Corte Neon.

O Teep de Contenção empurra no acerto. A Circular ao Corpo gasta quatro pontos extras da estamina de quem bloqueia. A Joelhada ao Tronco tira oito de estamina em acerto limpo. Cada soco da Sequência de Pressão tem sua própria janela de defesa. A Joelhada de Entrada e o Direto de Interceptação deslocam Khairo durante a preparação. O avanço e a retirada respeitam as cordas e deixam o lutador exposto a interrupções.

Iniciar o clinch custa 15 de estamina. A disputa dura 2,5 segundos. Quem apertar H mais vezes aplica uma joelhada. Em caso de empate, os lutadores se separam sem dano. A joelhada básica causa 8 de dano. Após a separação, há um segundo de intervalo antes de outra tentativa. Levantar a guarda no instante certo neutraliza a entrada com um parry.

<details>
<summary>60 quadros de combate em oito atlas · arquivos e prompts do ImageGen integrado</summary>

Pasta do projeto: `img khairo/tecnicas/`. Nas quatro folhas quadradas, a referência foi `img khairo/sprites_poses/khairo_air_punch_pose.png`. O texto comum foi seguido da descrição da respectiva folha.

```text
Use case: stylized-concept. Production transparent sprite atlas for Khairo, a side view 2D fighting game. Reference image is the character identity and rendering style. Render exactly the same curly dark-haired shirtless tan fighter, black hand and ankle wraps, red braided armbands, black Muay Thai shorts with white swirl and gold hem, full bare feet. Single square sprite sheet of exactly 3 columns and 3 rows, nine separated full-body figures. All face RIGHT, fixed side view, identical height and proportions and foot baseline in every square, centered hips, generous clear gutters, no clipping, no lettering or shadows outside the figure. Clean ink contours and painted anime anatomy matching reference. Every row is a distinct animation timeline with three distinct frames read left to right. True transparent background.

khairo_pernas.png
Top row: rising entry knee, from guarded step to forward knee raised to lowering knee. Middle row: close torso knee, both hands held forward in a collar tie pose, knee chambers then drives straight up then lowers. Bottom row: body roundhouse, coiled hip then horizontal shin extended at rib height then recoiling leg.

khairo_cotovelos.png
Top row: horizontal elbow, guard winds up then tight folded arm sweeps horizontally across chest then follows through. Middle row: ascending elbow, elbow tucked low then near elbow rises vertically above eye level then recovers. Bottom row: intercepting straight punch with a step, from tight guard to long straight extension then arm retracting.

khairo_passos.png
Top row: short backwards shuffle in high guard, rear foot leads then front foot follows then settle. Middle row: forward pressure step in tight guard, lead foot advances then rear foot follows then settle. Bottom row: two-hit pressure combination, chamber short straight then full lead straight then opposite hand hook in distinct silhouette.

khairo_clinch.png
Top row: grappling clinch entrance, reaching forward with open wrapped hands, then both forearms extended to a collar tie, then short braced holding posture angled forward. Middle row: held in a clinch, shoulders pulled in, forearms wedged inside, then pushing out with both palms to escape. Bottom row: front push kick, knee chamber to sole extended horizontally right then withdrawing knee to guard. Only the one protagonist in each cell, no second person.

treinador_clinch.png
Use case: stylized-concept. Transparent gameplay sprite sheet, three columns and two rows (six full body frames), landscape format, identical scale, feet level with bottom of each cell. The supplied image is a design and ink-rendering reference for the SAME older trainer with gray hair, gray beard, dark skin, black tank top, teal shorts, bare feet and white wrapped hands. Side view facing RIGHT in every cell, separate figures. Top row: hands reaching forward to grab; both arms holding an imaginary opponent close in a collar tie; one leg lifted delivering a compact close knee while hands hold. Bottom row: he is caught and hunches slightly with arms up; pushes both forearms out to escape; resets feet and returns to guard. Keep wide clear gutters all around each figure, no captions, no grid, no other person, real transparency.
```

Para os dois socos, o ImageGen recebeu a mesma referência do Khairo e o texto comum a seguir. O direto passou por uma revisão usando a primeira folha gerada.

```text
Use case: stylized-concept. Create a landscape 3-column 2-row transparent sprite sheet, exactly six separate full-body animation frames of Khairo facing RIGHT, feet grounded, clean gutters, no floor, no text, no other people. Supplied image is a reference for character and anime ink style only. Same young brown-skinned fighter with shaggy dark brown hair, bare muscular torso, black wraps on hands/ankles, dark red braided armbands, black Thai shorts with gold trim and white swirl, bare feet. Fixed scale, full-body side-on three-quarter view, identical camera and palette across frames. Read row-major. All frames share the same grounded base line. This is game character animation artwork.

khairo_jab.png
A quick left LEAD-hand jab, from a tall Muay Thai stance, lead shoulder and left foot forward. The nearer forearm is left; rear right fist remains tight against the cheek in every frame. Frame 1 relaxed high guard, frame 2 lead glove just leaves the guard, frame 3 jab halfway extended with slight shoulder lift, frame 4 lead fist fully extended toward RIGHT, frame 5 halfway retracted, frame 6 back at high guard. Body stays light and upright with little hip rotation, front foot stays planted. The role of the lead arm must read clearly at game scale.

khairo_direto.png
A rear-hand straight cross with an upright Muay Thai guard. His left shoulder and left foot start forward, right fist is farther back. Frame 1 poised compact high guard, frame 2 rear shoulder starts to turn, frame 3 rear heel lifts and hips rotate with rear elbow close in, frame 4 peak horizontal extension of right arm with right shoulder up, LEFT hand remains clearly at cheek, rear heel turned out, frame 5 elbow folding back along the same path, frame 6 balanced return to same tall guard. Make hip, rib cage, shoulder rotation obvious; anatomically clean foreshortening. Punch in frame four must project visibly farther right than the guard.

Revisão final de khairo_direto.png
Identity-preserving sprite sheet revision. First image is the existing six-frame cross sheet and costume reference. Fix the HAND and TORSO on this single 3 columns by 2 rows sheet, issue is the contact frame mistakenly looks like a jab. The character is facing screen RIGHT, left foot forward, RIGHT shoulder on viewer's LEFT at rest. It is the fist starting at the viewer's LEFT beside the cheek that travels across the torso and punches. At full extension (bottom left cell) his chest has turned away from the camera, showing the broad planes of the BACK and the striking-side rear shoulder blade, sightline along the RIGHT arm in the foreground across BOTH pectorals, extended fist at screen RIGHT. His non-striking fist remains tucked at his face behind the punching arm. Back heel turns up, back knee turns in, left foot stays planted, center of mass over forward foot. TOP ROW: side/three-quarter guard, coil, begin rotation. BOTTOM ROW: full back-rotated punch, visible partial retraction, high guard. Anime sprite art matching supplied design, bare feet, black and gold shorts. Single transparent atlas, no opponent, no lettering, no mat, identical full-body scale and clean gutters. Distinct silhouette and angle from a jab.
```

</details>

<details>
<summary>Cruzado do Khairo · seis quadros</summary>

O ImageGen integrado gerou `img khairo/tecnicas/khairo_cruzado.png` a partir da referência `img khairo/sprites_poses/khairo_air_punch_pose.png`.

```text
Stylized concept, game sprite atlas. Draw SIX full-body sprites of the same anime Muay Thai hero Khairo, standing barefoot on an invisible floor, facing RIGHT, arranged in a regular landscape 3x2 sheet with transparent background. Use the supplied picture for face, black handwraps, black ankelwraps, curly dark hair, bare muscled torso and black-gold shorts identity only. The movement here is a BOXING HOOK, a curved short punch, unmistakably different from his straight punch. The camera sees a three-quarter FRONT view of him with his left shoulder on the right of each cell. On contact, the punching arm is FOLDED SIDEWAYS like a capital L, elbow flared out to the SIDE at shoulder level, the back of the wrapped fist turning toward the viewer, foreshortened forearm sweeps back INWARD in front of chest. The elbow is the RIGHTMOST bony point, knuckles closer to camera and further LEFT than that elbow. Right glove stays next to jaw. Show the hip pivot. All six figures have identical standing scale and baseline and comfortable transparent margins. Frames top left through bottom right: high guard; coiled shoulder; raised and flared bent left elbow; PEAK of compact hook with large foreground wrapped fist and fully visible bent elbow; draw the folded arm back; guard again. No straightened arm in any cell, no jab, no outstretched hand, no kick, no drawn motion trails, no letters or text.
```

</details>

<details>
<summary>Prompt final da arte do Treinador</summary>

```text
Use case: stylized-concept.
Asset type: transparent 2D fighting game sprite sheet for the original indie game KHAIRO, with four poses of a new character named Treinador.
Input image: the supplied original Khairo character sprite is a reference for the rendering style only. Create a different individual, not a variation of the young protagonist.
Subject: a veteran Brazilian Muay Thai coach in his early 50s, muscular stocky build, deep warm-brown skin, short textured silver hair, a cropped gray mustache and beard, and a relaxed but observant expression. He wears a dark charcoal fitted sleeveless training shirt, worn muted petrol-teal satin Muay Thai shorts with restrained copper piping, cream hand wraps, dark ankle wraps and bare feet. Practical clothing with no text or logos.
Style and medium: match the reference's detailed hand-drawn game art, expressive anime anatomy, fine dark contours, painterly layered cel shading, warm highlights and deep soft shadows. The new coach should look strong, approachable and mature.
Composition: one square atlas, a strictly regular 2 by 2 grid with four separate full-body cutouts and genuinely transparent RGBA background throughout. No visible cell dividers, lettering, cast shadows, gradients or extra objects. Keep the entire body including feet and fingertips within its own quadrant, leaving clear gutters on every side. Use a consistent character scale, camera and armor-free outfit. Every pose faces screen right in the same three-quarter side view, with enough room in front of his body for an extended strike. In reading order: top left balanced relaxed fighting stance with both fists up, top right one clean fully extended straight punch, bottom left controlled fully extended front push kick at waist height with his support foot planted, bottom right tight upright defensive shell with forearms raised in front of face. Keep the support-foot sole at the same relative height within each cell and the core of his body close to the same horizontal position. Distinct silhouette for each pose. Deliver only the cutout atlas.
```

</details>

<details>
<summary>Prompts da primeira revisão de caminhada, soco, teep e defesa</summary>

**Caminhada**

```text
Use case: stylized-concept. The supplied sprite atlas is the exact identity reference for the original KHAIRO game character Treinador. Draw the SAME older muscular Brazilian Muay Thai coach in every panel. Preserve his short tightly curled silver hair, thick gray beard, full mature face, warm deep-brown skin, broad veteran build, dark charcoal sleeveless shirt, muted petrol-teal satin shorts with copper trim, cream hand wraps, black ankle wraps and bare toes. Match the fine black contours and detailed painterly cel shading of the reference. All frames face screen RIGHT in the same three-quarter 2D side-on view. Match foreground light, body size, facial proportions and clothing details across every frame. Output a real transparent RGBA sprite sheet, no wall, floor shadow, grid lines, numbering, text, extra characters, speed marks or cropping. Every complete figure inside its own equal rectangular cell with ample clear margins all around, including all feet and hands. Fixed camera, equal scale, faces stay on model. Keep pelvis near the cell center and align the supporting sole to a shared baseline near the bottom of each row.
Asset type: six consecutive frames of a seamless grounded fighting footwork loop. Strict landscape 3 by 2 atlas with exactly three columns and two rows, evenly spaced; top row frames 1–3, bottom row 4–6. Use a deliberate, clearly visible step cycle with alternating feet and small differences in torso height. This is a cautious Muay Thai guard shuffle, eyes on the opponent, fists raised close to the face in every panel. Row 1: (1) lead heel contacts the floor to the right and the rear leg trails, (2) lead foot fully planted bearing weight, rear heel raised and knees slightly flexed in the down position, (3) rear knee softens and the rear foot swings under the hips just off the floor, forward leg supporting. Row 2: (4) opposite foot reaches to the right with the first foot trailing, (5) new planted front foot bears the weight while the now-rear heel rises, (6) opposite passing position as the rear foot floats just under the hips and the supporting leg lengthens slightly, naturally leading back into panel one. Make the alternating steps unambiguously different left and right. Absolutely every frame remains grounded on at least one foot; no hopping, arms stay guarded. Leave modest transparent gutters, especially at the row seam.
```

**Soco**

```text
Use case: stylized-concept. The supplied sprite atlas is the exact identity reference for the original KHAIRO game character Treinador. Draw the SAME older muscular Brazilian Muay Thai coach in every panel. Preserve his short tightly curled silver hair, thick gray beard, full mature face, warm deep-brown skin, broad veteran build, dark charcoal sleeveless shirt, muted petrol-teal satin shorts with copper trim, cream hand wraps, black ankle wraps and bare toes. Match the fine black contours and detailed painterly cel shading of the reference. All frames face screen RIGHT in the same three-quarter 2D side-on view. Match foreground light, body size, facial proportions and clothing details across every frame. Output a real transparent RGBA sprite sheet, no wall, floor shadow, grid lines, numbering, text, extra characters, speed marks or cropping. Every complete figure inside its own equal rectangular cell with ample clear margins all around, including all feet and hands. Fixed camera, equal scale, faces stay on model. Keep pelvis near the cell center and align the supporting sole to a shared baseline near the bottom of each row.
Asset type: four animation frames for the Treinador's short lead-arm straight punch against an opponent on his right. Strict equal 2 by 2 square grid; full body and feet present in all cells. Top left: clearly visible preparation, rounded lead shoulder drawn slightly in, fist near cheek, hips poised, front foot planted. Top right: transitional half-extension, shoulder begins to drive forward while elbow is still visibly bent, fist moving towards an opponent's sternum. Bottom left: clean contact, the lead arm almost horizontal and just short of locked, weight supported by bent front knee, rear heel lightly raised, other fist stays at cheek. Bottom right: retraction, elbow folds and lead fist is halfway home, weight returns toward middle and other hand remains in guard. All fists at chest-to-shoulder height rather than punching upward. Punching limb and free limb stay the same across the sequence. Stand in all four frames; maintain feet on the ground. Allow extra room for full extension. Slightly wider transparent gutters at x=half and y=half.
```

**Chute**

```text
Use case: stylized-concept. The supplied sprite atlas is the exact identity reference for the original KHAIRO game character Treinador. Draw the SAME older muscular Brazilian Muay Thai coach in every panel. Preserve his short tightly curled silver hair, thick gray beard, full mature face, warm deep-brown skin, broad veteran build, dark charcoal sleeveless shirt, muted petrol-teal satin shorts with copper trim, cream hand wraps, black ankle wraps and bare toes. Match the fine black contours and detailed painterly cel shading of the reference. All frames face screen RIGHT in the same three-quarter 2D side-on view. Match foreground light, body size, facial proportions and clothing details across every frame. Output a real transparent RGBA sprite sheet, no wall, floor shadow, grid lines, numbering, text, extra characters, speed marks or cropping. Every complete figure inside its own equal rectangular cell with ample clear margins all around, including all feet and hands. Fixed camera, equal scale, faces stay on model. Keep pelvis near the cell center and align the supporting sole to a shared baseline near the bottom of each row.
Asset type: four successive key frames for a controlled front push kick (teep), with clear differences in the striking leg and an identical fully visible planted foot. Strict equal 2 by 2 square grid. Top left: high chamber, raise RIGHT knee in front of body toward screen right, heel pulled in under knee, lead hand measuring range and other fist up. Top right: unfolding phase, striking knee remains bent about 115 degrees and the foot goes halfway forward, support leg remains grounded. Bottom left: full horizontal waist-high front push kick to the right against an opponent, ball of foot forward and toes slightly up, striking leg nearly straight. Bottom right: recoiling after contact, retract kicking foot close to hip, knee still raised but visibly lower and torso already returning to a balanced stance. The same leg performs all phases, feet never duplicate and no step between cells. Maintain comparable pelvis position and support foot alignment. Keep all toes inside their respective cell. Extra transparent gutters across both seams.
```

**Defesa**

```text
Use case: stylized-concept. The supplied sprite atlas is the exact identity reference for the original KHAIRO game character Treinador. Draw the SAME older muscular Brazilian Muay Thai coach in every panel. Preserve his short tightly curled silver hair, thick gray beard, full mature face, warm deep-brown skin, broad veteran build, dark charcoal sleeveless shirt, muted petrol-teal satin shorts with copper trim, cream hand wraps, black ankle wraps and bare toes. Match the fine black contours and detailed painterly cel shading of the reference. All frames face screen RIGHT in the same three-quarter 2D side-on view. Match foreground light, body size, facial proportions and clothing details across every frame. Output a real transparent RGBA sprite sheet, no wall, floor shadow, grid lines, numbering, text, extra characters, speed marks or cropping. Every complete figure inside its own equal rectangular cell with ample clear margins all around, including all feet and hands. Fixed camera, equal scale, faces stay on model. Keep pelvis near the cell center and align the supporting sole to a shared baseline near the bottom of each row.
Asset type: four defensive animation poses for the same Treinador reacting to a strike from the right. Strict equal 2 by 2 square grid. Top left: guard closing, elbows rising and forearms approaching each other, hands just above cheek level, legs in a stable fighting stance. Top right: held high shell, gloves at temples and forearms close with torso tucked, feet fixed and face still partially visible through the guard. Bottom left: absorb a blocked impact, forearms jammed together slightly forward, trunk pulled back with knees flexed and shoulders tightened, feet stay planted. Bottom right: return from block, forearms loosen and move down toward a balanced ready guard, chin lifts slightly, same foot positions. These are four different full-body poses of one smooth defensive action with readable silhouette differences, no attacker, motion lines or hit effects. Equal scale, baseline and lighting, transparent gutters.
```

</details>




<details>
<summary>Prompts finais das reações de impacto</summary>

**Soco e chute**

```text
Use case: stylized-concept. Asset type: transparent animation atlas for an original 2D fighting game. Use the supplied existing Treinador sprite atlas as an exact identity and rendering reference. All four frames depict the same veteran coach: mature stocky muscular Muay Thai trainer, close silver curly hair, gray beard, warm brown skin, charcoal sleeveless top, dark petrol-teal satin Thai shorts with copper seams, cream cloth hand wraps, black ankle wraps, bare feet. Keep the original painterly anime shading, muscle proportions, ink edges and material colors. Each frame faces RIGHT in the same 3/4 fighting game camera, same size and character. Strict square 2 by 2 grid with equal cells and wide transparent gutters at both seams. Every figure is completely inside its own quadrant: feet, toes, head, hands all included. True RGBA transparency behind and between all four figures, no floor, label, props, effects, opponent, blood or lettering. Place the soles that touch the ground on the common baseline of each row. Every pose conveys an involuntary reaction to a landed fictional game strike and its recovery; these are different movements from deliberate blocking or dodging.
Top left, punch impact: sudden short snap of the head and upper shoulder away from screen right, eyes squeezed for an instant, chin turned slightly off axis, one arm falls slightly open, hips keep their line and both feet remain braced. Keep the lean mostly in the head and shoulders, not a defensive backward arch. Top right, punch recovery: chin tucks again, shoulders unwind toward the opponent, lead hand rises to its usual cheek-level guard, feet in the same spots. Bottom left, body kick impact: clearly fold forward and slightly across the ribs, visibly compress the abdomen and bend both knees, one forearm drops across the outside ribs while the other opens, face angled toward the hit with a restrained wince. Bottom right, body kick recovery: the coach regains his torso height and balance, elbow comes away from his ribs and both fists start coming back into guard. Body kick rows should read as a midsection impact, whereas the top row should read as a sharp head and upper-shoulder hit.
```

**Golpe baixo e ataque aéreo**

```text
Use case: stylized-concept. Asset type: transparent animation atlas for an original 2D fighting game. Use the supplied existing Treinador sprite atlas as an exact identity and rendering reference. All four frames depict the same veteran coach: mature stocky muscular Muay Thai trainer, close silver curly hair, gray beard, warm brown skin, charcoal sleeveless top, dark petrol-teal satin Thai shorts with copper seams, cream cloth hand wraps, black ankle wraps, bare feet. Keep the original painterly anime shading, muscle proportions, ink edges and material colors. Each frame faces RIGHT in the same 3/4 fighting game camera, same size and character. Strict square 2 by 2 grid with equal cells and wide transparent gutters at both seams. Every figure is completely inside its own quadrant: feet, toes, head, hands all included. True RGBA transparency behind and between all four figures, no floor, label, props, effects, opponent, blood or lettering. Place the soles that touch the ground on the common baseline of each row. Every pose conveys an involuntary reaction to a landed fictional game strike and its recovery; these are different movements from deliberate blocking or dodging.
Top left, low hit impact: the front leg on the right is knocked slightly off balance and lifts or bends at the knee, rear foot visibly stays planted, upper body tips forward a little, one hand opens downward to recover balance. This pose reads as a strike to the leg, with head and shoulders relatively upright. Top right, low hit recovery: front foot plants again and knee straightens partway while hands return toward guard, matching the first frame. Bottom left, downward aerial hit impact: force comes down from upper right, visibly compresses the shoulders and chest toward the ground and drives BOTH knees into a deep braced bend with both feet down. Chin tucks toward the chest and one hand opens near the knee, while shoulders visibly drop lower than in the low hit. Bottom right, aerial impact recovery: rises partway from the compressed stance, both feet still planted, shoulders lift and hands start returning to his usual guard. No part of the bottom row is a kicking or jumping attack: he is the fighter receiving the hit.
```

</details>


<details>
<summary>Prompts finais das passadas do Treinador</summary>

**Avanço**

```text
Use case: stylized-concept. Asset type: exact character continuation for the original KHAIRO fighting game. Use the supplied Treinador sprite as the identity AND rendering reference. Every image is the same older muscular Brazilian Muay Thai coach with the same closely cropped silver curly hair, gray beard and warm brown skin, charcoal sleeveless training shirt, dark petrol-teal satin shorts with fine copper trim, ivory cloth hand wraps, black ankle wraps and bare feet. Reproduce the reference's realistic anime anatomy, fine dark contours and warm painterly cel shading. SAME camera, SAME scale and art style in all four frames. Always face RIGHT in a three-quarter side view, including when traveling backward. True transparent RGBA background. Output one strict square 2 by 2 atlas, equally sized quadrants in reading order. All four complete figures are contained in their own cells, with generous gutters at both seams, and aligned planted soles on a shared baseline in each row. No background, ground shadow, dividers, motion lines, numbers or text. Keep the face, hips, and hands at comparable heights frame to frame, realistic small motions, no head bobbing or bounding. The arms maintain a loose guard near cheek level. IMPORTANT: a small grounded fighting shuffle, not a normal walk. The LEAD foot always remains to SCREEN RIGHT of the REAR foot, neither crosses. Keep the feet only as far apart as the coach's normal stance. The lifting foot barely leaves the floor.
Sequence: short guarded advance to screen RIGHT. Top left, setup: natural guard, both feet nearly flat, front knee a little bent and lead foot already slightly forward. Top right, lead foot moves to the right about half a foot length, the rear foot bears most of the weight and stays behind; lead heel is just about to touch. Bottom left, front foot receives the weight with sole planted, back heel rises, rear leg begins to follow close to the floor, with a subtle forward transfer through the hips. Bottom right, rear foot slides forward enough to recover the initial fighting stance, knees relax a little, weight remains centered. This last pose should blend neatly back to the setup. Show real but subtle differences between the four silhouettes, and keep the trainer's stature constant.
```

**Recuo**

```text
Use case: stylized-concept. Asset type: exact character continuation for the original KHAIRO fighting game. Use the supplied Treinador sprite as the identity AND rendering reference. Every image is the same older muscular Brazilian Muay Thai coach with the same closely cropped silver curly hair, gray beard and warm brown skin, charcoal sleeveless training shirt, dark petrol-teal satin shorts with fine copper trim, ivory cloth hand wraps, black ankle wraps and bare feet. Reproduce the reference's realistic anime anatomy, fine dark contours and warm painterly cel shading. SAME camera, SAME scale and art style in all four frames. Always face RIGHT in a three-quarter side view, including when traveling backward. True transparent RGBA background. Output one strict square 2 by 2 atlas, equally sized quadrants in reading order. All four complete figures are contained in their own cells, with generous gutters at both seams, and aligned planted soles on a shared baseline in each row. No background, ground shadow, dividers, motion lines, numbers or text. Keep the face, hips, and hands at comparable heights frame to frame, realistic small motions, no head bobbing or bounding. The arms maintain a loose guard near cheek level. IMPORTANT: a small grounded fighting shuffle, not a normal walk. The LEAD foot always remains to SCREEN RIGHT of the REAR foot, neither crosses. Keep the feet only as far apart as the coach's normal stance. The lifting foot barely leaves the floor.
Sequence: short guarded retreat to screen LEFT while the face, chest and fists still point RIGHT toward the opponent. Top left, natural guard, two relaxed bent knees, weight beginning to gather over the front foot. Top right, rear foot first travels a small amount to SCREEN LEFT just off the floor, while the lead foot remains fixed at screen right supporting the body. Bottom left, rear foot is planted and carries the weight, torso shifts slightly back, lead heel rises a little as the lead foot starts to follow, chin remains tucked. Bottom right, lead foot has slid a little left to restore the original stance distance, both feet nearly planted, shoulders settle back into relaxed guard. Keep the shuffle short and both knees low, never turn around or cross the legs. Distinguish rear-foot-first movement from advancing, with the last pose naturally leading to the setup.
```

</details>

## Conectar a arte de um rival

1. Abra a ficha em `data/characters/`. Os cinco arquivos correspondem aos nomes dos rivais.
2. Arraste a cena visual para **Presentation Scene** no Inspector. A raiz dela herda `FighterPresentation`. O lutador carrega o visual ao entrar na luta, com a origem nos pés. A apresentação do Khairo é um exemplo de implementação.
3. Configure **Body Size** e os recursos dos golpes se as proporções do rival pedirem. Cada `FighterMoveData` define a área de acerto, os tempos e a chave de animação que a cena visual recebe.
4. Abra `data/campaign/khairo_campaign.tres` para trocar a arena, a escala visual, o prêmio ou o perfil de um encontro. O prólogo tem um perfil próprio de Názuri. Uma arena adicional pode partir de `CombatScene.tscn` e manter os mesmos nós de integração.

As fichas já têm comportamento por regras e golpes provisórios. Odrak usa a joelhada como golpe independente nesta versão.

## Treinar e conectar uma política

O laboratório roda o combate do jogo no Godot sem renderização. A etapa de diversidade compara agentes com os mesmos golpes e atributos iniciais. O ajuste final usa os golpes e o ritmo de reação da ficha de cada rival. É um protótipo inspirado no Brisket que usa uma rede de decisão simples e um classificador de estilo. [Artigo do Brisket](https://arxiv.org/html/2211.02759)

Com Python e NumPy disponíveis, rode na raiz do projeto. No Windows, passe o executável **console** do Godot.

```powershell
python backend/brisket/train.py --godot "C:/caminho/Godot_v4.7.2-stable_win64_console.exe" --output data/campaign/policies --rivals varkai tazume
```

O treinador grava os recursos `*_policy.tres` e `evaluation.json` no destino indicado. Confira as vitórias, derrotas, lutas que excederam o limite e distribuição de comandos. Teste também a leitura do estilo em lutas manuais. Para ativar uma política aprovada, associe o recurso ao campo **AI Profile → Policy** da ficha do rival. O controlador valida o formato antes de ativá-lo. Fichas com o campo vazio seguem o comportamento por regras.

A versão 1 lê 13 valores que representam distância, movimento e altura do rival, vida e estamina dos dois lutadores, fase dos golpes, guarda, distância da parede e contato com o chão. As nove saídas representam esperar, avançar, recuar, defender, ataque leve, ataque pesado e os três espaços de técnica. O controlador filtra as ações por estado, estamina e alcance observado.
