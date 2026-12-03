import 'package:flutter/material.dart';
import '../core/garden_art.dart';
import '../core/text.dart';
import 'catalog.dart';

/// A second, game-specific explanation accompanies the catalog rules.
const guideTips = <String, List<String>>{
  'match3': [
    "Swap adjacent tiles or swipe to match at least three. Four in a line create a star; match a star to clear its row and column. Choose a goal or endless mode.",
    "이웃한 타일을 교환하거나 밀어 3개 이상 맞추세요. 한 줄에 4개를 맞추면 별이 생기고, 별을 맞추면 가로·세로가 제거돼요. 목표 또는 무한 모드를 선택하세요.",
    "隣のタイルを交換して3個以上そろえます。4個で星ができ、星をそろえると縦横が消えます。目標または無限モードを選べます。",
    "交换相邻方块，连成至少三个。四个成线生成星星，消除星星可清除整行整列。可选择目标或无尽模式。",
    "Intercambia fichas vecinas para unir tres o más. Cuatro en línea crean una estrella; al combinarla se limpia su fila y columna. Elige objetivo o modo infinito.",
  ],
  'block': [
    'Use the numbered piece buttons and rotate ↻. Leave space for larger pieces; aim for 1000 points.',
    '번호로 조각을 고르고 ↻로 돌려요. 큰 조각을 위한 빈칸을 남겨 1000점을 목표로 하세요.',
    '番号でピースを選び↻で回転。大きいピースの空間を残し、1000点を目指しましょう。',
    "用数字按钮选择拼块，按↻旋转。为较大的拼块留出空间，目标1000分。",
    "Elige con los botones numerados y gira con ↻. Deja espacio para piezas grandes; apunta a 1000 puntos.",
  ],
  'sudoku': [
    'Use ✎ for candidate notes and ⌫ to erase your entry. Start with rows that have many given numbers.',
    '✎로 메모하고 ⌫로 입력을 지워요. 주어진 숫자가 많은 줄부터 시작해요.',
    '✎で候補メモ、⌫で入力を消去。数字の多い行から始めましょう。',
    "用✎记候选数字，用⌫清除输入。从已知数字多的行开始。",
    "Usa ✎ para notas y ⌫ para borrar. Empieza por las filas con más números dados.",
  ],
  'merge2048': [
    'Flick anywhere in the board. Tiles slide toward your finger direction and equal tiles combine once per move.',
    '보드 어디서든 상하좌우로 튕겨요. 숫자가 손가락 방향으로 밀리고 같은 숫자는 한 수에 한 번씩 합쳐져요.',
    '盤面のどこでも上下左右にフリック。数字が指の方向へ動き、同じ数字は1手で1回合体します。',
    "在棋盘任意位置滑动。方块随手指方向移动，相同数字每步只能合并一次。",
    "Desliza en cualquier lugar del tablero. Las fichas van en esa dirección y las iguales se unen una vez por movimiento.",
  ],
  'water_sort': [
    'Tap two columns or drag from the source column to a destination. Complete four single-color columns.',
    '두 열을 누르거나 출발 열에서 도착 열로 드래그해요. 한 색으로 가득 찬 네 열을 만드세요.',
    '2列をタップするか、元の列から先の列へドラッグ。同色の4列を完成。',
    "点击两列或从起始列拖到目标列。完成四列单一颜色。",
    "Toca dos columnas o arrastra de una a otra. Completa cuatro columnas de un solo color.",
  ],
  'fruit_merge': [
    'Hold and drag to see the landing guide, then release. You can also tap. Wait between drops and avoid the danger line.',
    '누른 채 좌우로 움직이면 낙하 가이드가 보여요. 놓거나 탭하면 떨어집니다. 위험선을 넘지 않게 조심하세요.',
    '押したままドラッグすると落下ガイドを表示。離すかタップで落下。危険線に注意しましょう。',
    "按住拖动查看落点辅助线后松手，也可以点击。每次落下稍等，避免超过警戒线。",
    "Mantén y arrastra para ver la guía, luego suelta. También puedes tocar. Espera entre caídas y evita la línea de peligro.",
  ],
  'minesweeper': [
    'A revealed number counts nearby mines, including diagonals. Use flags to avoid known mines.',
    '숫자는 대각선을 포함한 주변 지뢰 수예요. 지뢰가 확실한 칸에 깃발을 꽂아요.',
    '数字は斜めを含む周囲の地雷数です。地雷と分かったマスに旗を置きましょう。',
    "数字表示含对角线在内的相邻地雷数。用旗子标出已知地雷。",
    "El número indica minas cercanas, incluidas las diagonales. Marca las minas conocidas con banderas.",
  ],
  'nonogram': [
    "Compare row and column clues. Runs of filled cells are separated by at least one empty cell. Choose 5, 7 or 10 squares per side.",
    "행과 열의 숫자를 비교하세요. 연속 칸 묶음 사이는 한 칸 이상 비어요. 5·7·10칸 보드를 선택할 수 있어요.",
    "行と列の数字を比較します。塗るまとまりの間は1マス以上空きます。5・7・10マスを選べます。",
    "比较行列线索，填色区段之间至少留一格。可选5、7或10格棋盘。",
    "Compara las pistas de filas y columnas. Separa los grupos con al menos una casilla vacía. Elige 5, 7 o 10 por lado.",
  ],
  'memory': [
    'If two cards differ, remember their positions before they turn back.',
    '두 카드가 다르면 다시 뒤집히기 전에 위치를 기억해요.',
    '違うカードが出たら、裏返る前に位置を覚えましょう。',
    "若两张卡片不同，在它们翻回前记住位置。",
    "Si dos cartas son distintas, recuerda su posición antes de que se oculten.",
  ],
  'pipe': [
    'Begin with corners and edges; no open pipe end should face outside the board.',
    '모서리부터 시작해요. 파이프 끝이 바깥을 향하면 안 돼요.',
    '角や端から始めましょう。パイプの端を盤外に向けないように。',
    "从角落和边缘开始。不要让任何开口朝向棋盘外。",
    "Empieza por esquinas y bordes. Ningún extremo abierto debe apuntar fuera del tablero.",
  ],
  'triple_tile': [
    'Look for a third copy before taking more kinds. The tray shows collected tiles.',
    '다른 종류를 집기 전에 세 번째 같은 타일을 찾아요. 트레이에 모은 타일이 보여요.',
    '違う種類を取る前に3枚目を探しましょう。トレイに集めた牌を表示します。',
    "拿不同种类前先寻找第三张相同牌。托盘显示已收集的牌。",
    "Busca una tercera ficha igual antes de recoger otras clases. La bandeja muestra las recogidas.",
  ],
  'number_connect': [
    'For example, select 4 and then an adjacent 6. Plan pairs so no numbers remain stranded.',
    '예를 들어 4와 이웃한 6을 차례로 눌러요. 남겨질 숫자까지 고려하세요.',
    '例えば4、その隣の6を選びます。孤立する数字がないよう考えましょう。',
    "例如依次选4和相邻的6。规划配对，避免数字落单。",
    "Por ejemplo, selecciona 4 y un 6 contiguo. Planifica las parejas para no aislar números.",
  ],
  'sliding': [
    'Flick a number toward an adjacent blank, or tap it. Solve the top rows first.',
    '빈칸에 인접한 숫자를 빈칸 방향으로 밀거나 눌러요. 윗줄부터 맞추세요.',
    '空欄の隣の数字を空欄へフリック、またはタップ。上の行からそろえましょう。',
    "将数字滑向相邻空格，或点击它。先完成上方几行。",
    "Desliza un número hacia el hueco contiguo o tócalo. Resuelve primero las filas superiores.",
  ],
  'maze': [
    'Flick in the direction you want to move, or tap an adjacent open tile. Dead ends can be retraced.',
    '원하는 방향으로 밀거나 인접한 열린 칸을 눌러요. 막다른 길은 되돌아오세요.',
    '進む方向にフリック、または隣の空きマスをタップ。行き止まりから戻れます。',
    "向目标方向滑动或点击相邻通路。遇到死路可折返。",
    "Desliza hacia donde quieras ir o toca una casilla libre contigua. Puedes volver en los callejones sin salida.",
  ],
  'gomoku': [
    'Pass the device after each move. Five can be horizontal, vertical or diagonal.',
    '돌을 놓은 뒤 상대에게 기기를 넘겨요. 가로·세로·대각선 모두 인정돼요.',
    '1手ごとに相手へ端末を渡します。縦横斜めの5つが有効です。',
    "每步后将设备交给对方。横、竖、斜线都算五连。",
    "Pasa el dispositivo tras cada turno. La línea puede ser horizontal, vertical o diagonal.",
  ],
  'tic_tac_toe': [
    'Choose an empty square. Block the opponent if they already have two in a line.',
    '빈칸을 눌러요. 상대가 두 개를 이어 놓았다면 세 번째 칸을 막으세요.',
    '空きマスを選びます。相手が2つ並べたら3つ目を防ぎましょう。',
    "选择空格。如果对手已有两个连成一线，记得堵住。",
    "Elige una casilla vacía. Bloquea al rival si ya tiene dos en línea.",
  ],
  'connect4': [
    'Tap a column or flick downward from it. The disc falls to the lowest free cell; watch diagonal lines.',
    '열을 누르거나 해당 열에서 아래로 튕겨요. 원판은 가장 아래 빈칸으로 떨어져요. 대각선도 확인하세요.',
    '列をタップするか下方向へフリック。石は一番下の空きマスへ落ちます。斜めにも注意。',
    "点击一列或从该列向下滑。棋子落到最低空格，注意斜线。",
    "Toca una columna o desliza hacia abajo. La ficha cae al hueco inferior; vigila las diagonales.",
  ],
  'snake': [
    'Flick up/down/left/right to turn instantly. Avoid reversing into your own body.',
    '상하좌우로 튕기면 즉시 방향이 바뀌어요. 몸 쪽으로 역주행하지 마세요.',
    '上下左右にフリックすると即座に方向転換。自分の体に逆走しないように。',
    "上下左右滑动立即转向。不要反向撞到自己的身体。",
    "Desliza en las cuatro direcciones para girar al instante. Evita invertir la marcha contra tu cuerpo.",
  ],
  'brick_breaker': [
    'Keep your finger on the board and slide horizontally. The paddle follows across columns.',
    '손가락을 보드에 댄 채 좌우로 움직이면 패들이 열을 따라 움직여요. 공을 놓치지 마세요.',
    '盤面に指を置き左右へドラッグ。パドルが列を追従します。球を逃さないように。',
    "手指按住棋盘水平滑动，球拍会跟随手指跨列移动。",
    "Mantén el dedo sobre el tablero y desliza horizontalmente. La pala sigue tu dedo.",
  ],
  'ball_sort': [
    'Drag the source column to the destination, or tap both columns. Sort four colors.',
    '출발 열에서 도착 열로 드래그하거나 두 열을 눌러요. 네 색을 정렬하세요.',
    '元の列から先へドラッグ、または2列をタップ。4色をそろえます。',
    "从起始列拖到目标列，或点击两列。将四种颜色分类。",
    "Arrastra de la columna inicial a la final o toca ambas. Ordena cuatro colores.",
  ],
  'nuts_bolts': [
    'Drag between bolts or tap both columns. Only the top nut can move.',
    '볼트 사이를 드래그하거나 두 열을 눌러요. 맨 위 너트만 움직여요.',
    'ボルト間をドラッグするか2列をタップ。一番上のナットのみ動きます。',
    "在螺栓之间拖动或点击两列。只能移动最上面的螺母。",
    "Arrastra entre pernos o toca ambas columnas. Solo se mueve la tuerca superior.",
  ],
  'dot_connect': [
    'Tap neighboring cells one by one. Complete each pair before starting another path.',
    '이웃 칸을 하나씩 눌러 이어가요. 한 쌍을 완성하고 다른 길을 시작하세요.',
    '隣のマスを1つずつタップ。1組をつないでから次の道へ進みましょう。',
    "逐个点击相邻格。完成一对后再开始另一条路径。",
    "Toca las casillas vecinas de una en una. Completa cada pareja antes de otra ruta.",
  ],
  'tangram': [
    "Choose a piece, rotate or flip it, then tap the grid to fill the silhouette without overlaps. Older boards use block pieces.",
    "조각을 고르고 회전·반전한 뒤 격자를 눌러 겹치지 않게 실루엣을 채우세요. 이전 저장판은 블록 조각을 사용해요.",
    "ピースを選び回転・反転して、重ならないよう輪郭を埋めます。旧盤面はブロック式です。",
    "选择拼块，旋转或翻转，再点击网格填满轮廓且不重叠。旧存档采用方块。",
    "Elige, gira o refleja la pieza y toca la cuadrícula para completar la silueta sin superponer. Los tableros antiguos usan bloques.",
  ],
  'shikaku': [
    'A clue 6 could cover a 2×3 rectangle or a 1×6 rectangle. Rectangles cannot overlap.',
    '숫자 6은 2×3 또는 1×6 사각형이 될 수 있어요. 서로 겹치면 안 돼요.',
    '数字6なら2×3や1×6の長方形です。重ねないようにしましょう。',
    "数字6可覆盖2×3或1×6的矩形。矩形不能重叠。",
    "Una pista 6 admite un rectángulo de 2×3 o 1×6. No pueden superponerse.",
  ],
  'one_stroke': [
    'Tap adjacent open tiles one at a time. Plan the route so no unvisited pocket remains.',
    '이웃한 열린 칸을 하나씩 눌러요. 방문하지 못하는 칸이 남지 않게 길을 정해요.',
    '隣の空きマスを1つずつ押します。取り残す場所がないように進みましょう。',
    "依次点击相邻通路。规划路线，不要留下未访问的孤立区域。",
    "Toca casillas libres contiguas una a una. Planea la ruta para no dejar zonas sin visitar.",
  ],
  'solitaire': [
    'The waste card is shown beside the stock count. Tap a legal rank or the stock button if necessary.',
    '기준 카드와 남은 카드 수를 확인해요. 이어지는 카드를 누르고 없으면 뽑기 버튼을 사용해요.',
    '基準札と山札枚数を確認。続く札か、必要なら山札ボタンを押しましょう。',
    "弃牌显示在牌堆数量旁。点击合法牌，必要时按牌堆按钮。",
    "El descarte aparece junto a la cantidad de cartas del mazo. Toca un valor válido o el mazo si hace falta.",
  ],
  'mahjong': [
    "Match identical tiles with a free side. In two-layer mode, remove the top tiles to reveal those underneath.",
    "좌우 한쪽이 열린 같은 패를 맞추세요. 2층 모드에서는 위의 패를 제거하면 아래 패가 나타나요.",
    "左右どちらかが空いた同じ牌を合わせます。2層モードでは上の牌を取ると下の牌が現れます。",
    "配对至少一侧空闲的相同牌。双层模式移除上层牌后露出下层牌。",
    "Empareja fichas iguales con un lado libre. En dos capas, retira las superiores para descubrir las inferiores.",
  ],
  'dice_merge': [
    'Tap neighboring dice or swipe. Long lines and chain reactions earn more points; target 900.',
    '인접 주사위를 누르거나 밀어요. 긴 줄과 연쇄 매치로 900점을 목표로 해요.',
    '隣のサイコロを選ぶかスワイプ。長い列と連鎖で900点を目指しましょう。',
    "点击相邻骰子或滑动。长连线和连锁反应分数更高，目标900分。",
    "Toca dados vecinos o desliza. Las líneas largas y reacciones en cadena dan más puntos; meta 900.",
  ],
  'ring_sort': [
    'Drag from one column to another or tap both to move the top ring.',
    '열 사이를 드래그하거나 두 열을 눌러 맨 위 링을 옮겨요.',
    '列間をドラッグまたは2列をタップして一番上のリングを移動。',
    "从一列拖到另一列，或点击两列，移动最上面的环。",
    "Arrastra entre columnas o toca ambas para mover el anillo superior.",
  ],
  'checkers': [
    'Tap your piece and then its diagonal destination. Watch the current player indicator.',
    '자신의 말과 대각선 도착 칸을 차례로 눌러요. 현재 차례를 확인하세요.',
    '自分の駒と斜めの移動先を順に押します。手番表示を確認しましょう。',
    "点击己方棋子再点斜向目标，注意当前玩家提示。",
    "Toca tu ficha y después el destino diagonal. Observa el indicador del turno.",
  ],
  'othello': [
    'Place a disc on an empty square that sandwiches at least one opponent disc in a line.',
    '상대 돌을 일직선으로 하나 이상 사이에 끼울 수 있는 빈칸을 눌러요.',
    '相手の石を1つ以上直線で挟める空きマスを選びます。',
    "将棋子放在空格中，使至少一个对手棋子被夹在同一条线上。",
    "Coloca una ficha en una casilla vacía que encierre al menos una rival en una línea.",
  ],
  'mancala': [
    'Tap a bowl on your side. Watch each player’s seed counter and aim to collect more.',
    '자기 쪽 그릇을 눌러요. 양쪽 씨앗 수를 확인하며 많이 모으세요.',
    '自分側の器を押します。両者の種の数を見ながら多く集めましょう。',
    "点击己方的碗，注意双方种子计数，争取收集更多。",
    "Toca un cuenco de tu lado. Mira los contadores de semillas y procura recoger más.",
  ],
  'chess': [
    "Find the unique checkmate in one move using the king and queen or rook. Tap a piece and its destination.",
    "킹과 퀸 또는 룩으로 한 수 체크메이트를 찾아요. 기물과 목적지를 차례로 누르세요.",
    "キングとクイーンまたはルークで一手詰めを探します。駒と移動先をタップ。",
    "用王与后或车一步将死。点击棋子，再点击目标格。",
    "Encuentra el mate en una jugada con rey y dama o torre. Toca la pieza y su destino.",
  ],
  'word_search': [
    'The word list uses English intentionally. Tap the first and last letters; check all listed words.',
    '단어 목록은 영어 학습용으로 영어를 유지해요. 첫 글자와 마지막 글자를 눌러 모두 찾으세요.',
    '単語は英語学習用です。最初と最後の文字を押し、一覧の語をすべて探しましょう。',
    "本游戏特意使用英语词表。点击首尾字母，核对所有列出的单词。",
    "La lista usa inglés intencionadamente. Toca la primera y última letra; revisa todas las palabras.",
  ],
  'word_connect': [
    'Tap neighboring letters in order, then ✓ to submit. Use × to clear your current path.',
    '인접 글자를 순서대로 눌러 ✓로 제출해요. ×로 연결을 초기화해요.',
    '隣接する文字を順番に押し✓で送信。×で現在の経路を消去。',
    "按顺序点击相邻字母，再按✓提交。按×清除当前路径。",
    "Toca letras vecinas en orden y luego ✓ para enviar. Usa × para borrar la ruta actual.",
  ],
  'cross_sums': [
    'Select a cell and use the number keys. Compare each row or column with its clue sum.',
    '칸을 선택하고 숫자 키를 눌러요. 각 행·열의 합을 단서와 비교하세요.',
    'マスを選び数字キーを使います。行・列の和をヒントと比べましょう。',
    "选择格子，用数字键输入。将每行或列与其总和线索比较。",
    "Selecciona una casilla y usa las teclas numéricas. Compara cada fila o columna con su suma.",
  ],
  'number_fill': [
    'Select a blank and enter a number with the keys. Follow the chain between given numbers.',
    '빈칸을 고르고 키로 숫자를 넣어요. 주어진 숫자 사이를 연속된 수로 이어요.',
    '空欄を選びキーで数字を入れます。与えられた数字の間をつなげましょう。',
    "选择空格并用数字键输入。沿着已知数字之间的链条填数。",
    "Elige un hueco e introduce un número. Sigue la cadena entre los números dados.",
  ],
  'lights': [
    'A tap changes the light and its orthogonal neighbors. Try reducing lit squares from an edge.',
    '누른 칸과 상하좌우 조명이 바뀌어요. 가장자리부터 불을 줄여봐요.',
    '押したマスと上下左右が切り替わります。端から点灯を減らしてみましょう。',
    "点击会改变该灯及上下左右的灯。试着从边缘减少亮灯。",
    "Un toque cambia esa luz y sus vecinas ortogonales. Prueba a reducir las luces desde un borde.",
  ],
  'sokoban': [
    'Flick anywhere on the board to walk or push a crate. Avoid corners unless they are goals.',
    '보드에서 원하는 방향으로 밀면 이동하거나 상자를 밀어요. 목표가 아닌 모서리를 조심하세요.',
    '盤面をフリックして歩くか箱を押します。ゴール以外の角に注意。',
    "在棋盘任意位置滑动以行走或推箱。除非是目标，否则避开角落。",
    "Desliza en cualquier parte para caminar o empujar una caja. Evita las esquinas que no sean metas.",
  ],
  'bridges': [
    'Tap aligned islands repeatedly to cycle bridge count. Every island must join the same network.',
    '일직선의 섬을 반복 선택해 다리 수를 바꿔요. 모든 섬을 한 네트워크로 이어요.',
    '直線上の島を繰り返し選び本数を変更。全島を1つのネットワークにしましょう。',
    "反复点击对齐的岛改变桥数。所有岛必须属于同一网络。",
    "Toca repetidamente islas alineadas para cambiar la cantidad de puentes. Todas deben pertenecer a la misma red.",
  ],
  'block_escape': [
    'Put your finger on any block and slide along its allowed axis. Open the red exit path.',
    '움직일 블록에 손가락을 대고 이동 가능한 방향으로 밀어요. 빨간 블록 출구를 열어요.',
    '動かすブロックに指を置いて可能な軸へスライド。赤ブロックの出口を開けましょう。',
    "按住任一积木沿允许方向滑动，为红色出口清出通道。",
    "Pon el dedo en un bloque y deslízalo por su eje permitido. Abre el camino a la salida roja.",
  ],
  'rotating_maze': [
    'Use ↻ to rotate; flick in a direction or tap an adjacent open square to reach the flag.',
    '↻로 보드를 돌리고 상하좌우로 밀거나 인접 칸을 눌러 깃발로 가세요.',
    '↻で盤面を回し、フリックや隣のマスで旗へ。',
    "按↻旋转，滑动或点击相邻通路走到旗帜。",
    "Usa ↻ para girar; desliza o toca una casilla libre contigua para llegar a la bandera.",
  ],
  'mirror': [
    'Tap a mirror to change its angle. Follow the beam from its source to the goal.',
    '거울을 눌러 각도를 바꿔요. 광선이 시작점에서 목표로 이어지는지 보세요.',
    '鏡を押して角度を変えます。光が始点から目標に届くか確認しましょう。',
    "点击镜子改变角度。沿光束从光源追踪到目标。",
    "Toca un espejo para cambiar su ángulo. Sigue el rayo desde su origen hasta la meta.",
  ],
  'hex_merge': [
    'Tap a hexagon then an adjacent equal number. Keep room for higher-number tiles.',
    '육각형을 누르고 이웃한 같은 숫자를 선택해요. 높은 숫자를 위한 공간을 남겨요.',
    '六角形と隣の同じ数字を順に押します。大きな数字の場所を残しましょう。',
    "点击六边形，再选择相邻的相同数字。为更高数字留出空间。",
    "Toca un hexágono y después un número igual vecino. Deja espacio para fichas de valor superior.",
  ],
  'polygon_fill': [
    'Choose a numbered piece, rotate ↻ if needed, and tap the top-left placement cell.',
    '번호로 조각을 고르고 필요하면 ↻로 돌린 뒤 왼쪽 위 배치 칸을 눌러요.',
    '番号でピースを選択し必要なら↻で回転、左上の配置マスを押しましょう。',
    "选编号拼块，需要时按↻旋转，点击放置区域左上格。",
    "Elige una pieza numerada, gira con ↻ si hace falta y toca la casilla superior izquierda.",
  ],
  'reaction': [
    'Do not tap during the waiting signal. Tap the flower when the board changes to green.',
    '대기 신호일 때 누르지 마세요. 보드가 초록색으로 바뀌면 꽃을 눌러요.',
    '待機中は押さず、盤面が緑に変わったら花をタップ。',
    "等待信号时不要点击。棋盘变绿时点击花朵。",
    "No toques durante la señal de espera. Toca la flor cuando el tablero se vuelva verde.",
  ],
  'rhythm': [
    'Watch the lowest row. Tap a lane as its note reaches that row; the timing is visual.',
    '맨 아래 줄을 보세요. 노트가 도착한 레인을 눌러요. 화면으로 타이밍을 판단해요.',
    '一番下の行を見てノーツが着いたレーンをタップ。画面でタイミングを判断します。',
    "观察最下方一行。音符到达该行时点击对应轨道，节奏由画面提示。",
    "Observa la fila inferior. Toca el carril cuando llegue la nota; el ritmo es visual.",
  ],
  'pinball': [
    'Drag horizontally to move the paddle directly under your finger. Keep the ball bouncing to 100.',
    '좌우로 드래그해서 손가락 아래 패들을 옮겨요. 100점까지 공을 튕기세요.',
    '左右にドラッグしてパドルを指の下へ。球を跳ね返し100点へ。',
    "水平拖动，使球拍直接跟随手指。持续反弹，直到100分。",
    "Arrastra horizontalmente para mover la pala bajo el dedo. Mantén la bola rebotando hasta 100 puntos.",
  ],
  'duel': [
    'Play together on one device: each player taps their own marked side only after the signal.',
    '한 기기에서 함께 해요. 신호가 나오면 각자 표시된 자기 쪽을 누르세요.',
    '1台で2人プレイ。合図が出てから自分の側を押しましょう。',
    "在同一设备上游玩：信号发出后，每人只点击自己的标记区域。",
    "Jugad en un dispositivo: cada jugador toca solo su lado marcado tras la señal.",
  ],
  'driving': [
    'Slide your finger between lanes before obstacles reach the car. You can also tap the lane.',
    '장애물이 자동차에 닿기 전에 손가락으로 차선을 바꿔요. 차선 터치도 가능해요.',
    '障害物が車に届く前にドラッグで車線変更。車線タップもできます。',
    "在障碍物到达车辆前滑动手指切换车道，也可直接点击车道。",
    "Desliza entre carriles antes de que los obstáculos alcancen el coche. También puedes tocar el carril.",
  ],
};

Future<bool> showGameGuide(
  BuildContext context,
  GameInfo info,
  int lang, {
  bool intro = false,
  Future<void> Function()? onPractice,
}) async {
  final result = await showModalBottomSheet<int>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: GardenArt(
                    kind: games.indexOf(info),
                    glyph: info.icon,
                    size: 94,
                  ),
                ),
                Text(
                  info.name(lang),
                  textAlign: TextAlign.center,
                  style: Theme.of(c).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                _GuideStep(
                  number: 1,
                  title: tr('goalRules', lang),
                  body: info.help(lang),
                ),
                const SizedBox(height: 10),
                _GuideStep(
                  number: 2,
                  title: tr('playTip', lang),
                  body: guideTips[info.id]?[lang] ?? info.help(lang),
                ),
                if (info.id == 'match3') ...[
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < 3; i++)
                        const GardenArt(kind: 0, size: 42),
                      const Icon(Icons.arrow_forward_rounded),
                      Icon(
                        Icons.auto_awesome_rounded,
                        color: Theme.of(c).colorScheme.primary,
                        size: 35,
                      ),
                    ],
                  ),
                ],
                if (info.twoPlayers)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      tr('localTwo', lang),
                      textAlign: TextAlign.center,
                    ),
                  ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(c, 1),
                  icon: Icon(
                    intro ? Icons.play_arrow_rounded : Icons.check_rounded,
                  ),
                  label: Text(tr(intro ? 'startGame' : 'confirm', lang)),
                ),
                if (onPractice != null)
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pop(c, 2),
                    icon: const Icon(Icons.school_outlined),
                    label: Text(tr('practiceMode', lang)),
                  ),
              ],
            ),
          ),
        ),
      );
  if (result == 2) {
    await onPractice?.call();
    return false;
  }
  return result == 1;
}

class _GuideStep extends StatelessWidget {
  const _GuideStep({
    required this.number,
    required this.title,
    required this.body,
  });
  final int number;
  final String title, body;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(radius: 15, child: Text('$number')),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text(body, style: const TextStyle(height: 1.45)),
            ],
          ),
        ),
      ],
    ),
  );
}
