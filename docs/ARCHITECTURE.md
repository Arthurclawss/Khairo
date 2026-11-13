# Arquitetura dos lutadores

Esta é a base técnica que mecânicas, animações e novos personagens devem respeitar.

## Cena comum

`scenes/characters/FighterBase.tscn` é a única implementação estrutural de lutador.
Jogador e IA instanciam essa mesma cena e recebem controladores diferentes.

- `FighterBase`: coordena os componentes e é o único nó que move o `CharacterBody2D`.
- `BodyCollider`: colisão física do corpo.
- `Hurtbox`: região que pode receber golpes.
- `Hitbox`: região ofensiva; permanece monitorando e só causa dano quando está ativa.
- `Components/FSM`: valida estados mecânicos.
- `Components/Resources`: vida, stamina e recuperação.
- `Components/Movement`: calcula velocidade sem mover o corpo diretamente.
- `Components/Combat`: controla preparação, fase ativa e recuperação de um golpe.
- `ControllerSlot`: recebe um controlador humano ou de IA em tempo de execução.
- `VisualRoot`: único local onde sprites e animações visuais devem ser adicionados.
- `Markers`: pontos estáveis para efeitos, impacto e orientação.

O ponto `(0, 0)` de um lutador representa seus pés. Sprites devem ser desenhados acima
desse ponto. Nunca se deve espelhar o `CharacterBody2D` inteiro; somente `VisualRoot`.

## Contrato de controle

Todo controlador herda `FighterController` e preenche um `FighterIntent`. O núcleo não
consulta teclado nem contém decisões de IA. Os comandos já previstos são movimento,
defesa, ataque leve, ataque pesado, técnica e esquiva.

## Dados

- `FighterCharacterData`: atributos, dimensões, cor provisória e slots de golpes.
- `FighterMoveData`: dano, custo, tempos, hitbox e chaves de apresentação.

Recursos `.tres` são configurações compartilhadas e não devem ser alterados durante a
luta. Vida, stamina, timers e estado atual pertencem aos componentes da instância.

## Regras para extensões

1. Um personagem novo recebe um novo `FighterCharacterData`; não copie `FighterBase.gd`.
2. Um golpe novo recebe um novo `FighterMoveData`; não fixe dano ou duração no código.
3. IA e jogador devem produzir `FighterIntent`; não comandam FSM ou hitboxes diretamente.
4. A apresentação observa estados e sinais; não decide dano, alcance ou transições.
5. A arena conecta lutadores, HUD e vitória; não acessa caminhos internos dos componentes.
6. A hitbox filtra time e deduplica alvos por ataque, permitindo novos modos e equipes.

## Próximas extensões previstas

- Inputs e execução para ataque pesado, técnica e esquiva.
- `AnimationPlayer` ou `AnimatedSprite2D` dentro de `VisualRoot`.
- Knockback, hitstop e feedback de impacto.
- Limites físicos da arena.
- Testes automatizados para FSM, recursos, golpes e cena integrada.
