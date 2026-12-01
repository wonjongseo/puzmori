enum Genre { match, logic, board, action }

class GameInfo {
  const GameInfo(
    this.id,
    this.names,
    this.genre,
    this.icon,
    this.rules, {
    this.twoPlayers = false,
    this.live = false,
  });
  final String id, icon;
  final List<String> names, rules;
  final Genre genre;
  final bool twoPlayers, live;
  String name(int language) => names[language];
  String help(int language) => rules[language];
}

const games = <GameInfo>[
  GameInfo(
    'match3',
    ['Bloom Match', '블룸 매치', 'ブルームマッチ'],
    Genre.match,
    '✿',
    [
      'Tap neighbors or swipe a tile to match 3 or more. Reach the target in 30 moves.',
      '인접 타일을 누르거나 밀어서 3개 이상 맞추세요. 30수 안에 목표 점수를 달성하세요.',
      '隣をタップまたはスワイプして3個以上そろえ、30手以内に目標点へ。',
    ],
  ),
  GameInfo(
    'block',
    ['Block Garden', '블록 가든', 'ブロックガーデン'],
    Genre.match,
    '▦',
    [
      'Choose a piece and tap its top-left position. Clear full rows and columns.',
      '조각 선택 후 왼쪽 위 위치를 누르세요. 완성된 줄을 지우세요.',
      'ピースを選び左上の位置をタップ。列や行を消去。',
    ],
  ),
  GameInfo(
    'sudoku',
    ['Sudoku', '스도쿠', '数独'],
    Genre.logic,
    '9',
    [
      'Choose an empty square and enter 1–9. Each row, column and box must be unique.',
      '빈칸을 선택하고 1~9를 입력하세요. 행·열·박스 안에서 숫자가 겹치면 안 됩니다.',
      '空欄に1〜9を入れ、各行・列・箱で重複させない。',
    ],
  ),
  GameInfo(
    'merge2048',
    ['Number Grove', '넘버 그로브', 'ナンバーグローブ'],
    Genre.match,
    '2ⁿ',
    [
      'Swipe the board in any direction to merge equal numbers. Reach 2048.',
      '보드를 상하좌우로 밀어 같은 숫자를 합쳐 2048을 만드세요.',
      '盤面を上下左右にスワイプし、同じ数字を合体して2048へ。',
    ],
  ),
  GameInfo(
    'water_sort',
    ['Color Pour', '컬러 포어', 'カラーポア'],
    Genre.logic,
    '◒',
    [
      'Tap a source then a destination. Pour onto the same color or an empty tube.',
      '출발 용기와 도착 용기를 선택하세요. 같은 색 또는 빈 용기에 부으세요.',
      '元と先の容器を選択。同色または空の容器に注ぐ。',
    ],
  ),
  GameInfo(
    'fruit_merge',
    ['Fruit Drop', '프루트 드롭', 'フルーツドロップ'],
    Genre.match,
    '●',
    [
      'Drag to aim and release to drop, or tap a position. Equal touching fruit merge.',
      '드래그해 조준하고 손을 놓거나 위치를 눌러 과일을 떨어뜨리세요. 같은 과일이 합쳐집니다.',
      'ドラッグで狙って離すか、位置をタップして果物を落とす。同じ果物は合体します。',
    ],
    live: true,
  ),
  GameInfo(
    'minesweeper',
    ['Mine Meadow', '마인 메도우', 'マインメドウ'],
    Genre.logic,
    '✳',
    [
      'Reveal all safe squares. Long-press to flag a mine. The first reveal is safe.',
      '안전한 칸을 모두 여세요. 길게 눌러 깃발을 꽂으세요. 첫 칸은 안전합니다.',
      '安全なマスをすべて開く。長押しで旗。最初のマスは安全。',
    ],
  ),
  GameInfo(
    'nonogram',
    ['Pixel Bloom', '픽셀 블룸', 'ピクセルブルーム'],
    Genre.logic,
    '▧',
    [
      'Use row and column clues to fill the picture. Long-press to mark an empty cell.',
      '행·열 단서로 그림을 채우세요. 길게 누르면 빈칸을 표시합니다.',
      '行と列のヒントで絵を完成。長押しで空白をマーク。',
    ],
  ),
  GameInfo(
    'memory',
    ['Memory Leaves', '메모리 리브', 'メモリーリーフ'],
    Genre.logic,
    '◇',
    [
      'Turn over two cards at a time and find all matching pairs.',
      '카드를 두 장씩 뒤집어 모든 짝을 찾으세요.',
      'カードを2枚ずつめくってすべてのペアを探す。',
    ],
  ),
  GameInfo(
    'pipe',
    ['Pipe Flow', '파이프 플로우', 'パイプフロー'],
    Genre.logic,
    '╬',
    [
      'Rotate each tile until every pipe endpoint connects to its neighbor.',
      '파이프를 회전해 모든 끝이 이웃과 연결되도록 하세요.',
      'パイプを回転させ、すべての端を隣とつなぐ。',
    ],
  ),
  GameInfo(
    'triple_tile',
    ['Tile Trio', '타일 트리오', 'タイルトリオ'],
    Genre.match,
    'Ⅲ',
    [
      'Pick tiles into a tray. Three equal tiles disappear. Do not fill the tray.',
      '타일을 트레이에 넣으세요. 같은 타일 3개가 사라집니다. 트레이를 채우지 마세요.',
      'タイルをトレイへ。同じ3枚が消える。満杯にしない。',
    ],
  ),
  GameInfo(
    'number_connect',
    ['Sum Link', '섬 링크', 'サムリンク'],
    Genre.logic,
    'Σ',
    [
      'Remove adjacent pairs whose sum is 10. Clear the board.',
      '합이 10인 인접 숫자 쌍을 지워 보드를 비우세요.',
      '合計10の隣接ペアを消して盤面を空にする。',
    ],
  ),
  GameInfo(
    'sliding',
    ['Slide Mosaic', '슬라이드 모자이크', 'スライドモザイク'],
    Genre.logic,
    '▣',
    [
      'Swipe or tap a numbered tile beside the empty space. Restore 1–15 in order.',
      '빈칸 옆 숫자를 빈칸으로 밀거나 눌러서 1~15를 차례로 복원하세요.',
      '空欄の隣の数字をスワイプまたはタップ。1〜15を順に復元。',
    ],
  ),
  GameInfo(
    'maze',
    ['Forest Maze', '숲 미로', '森の迷路'],
    Genre.logic,
    '⌘',
    [
      'Swipe in four directions to walk to the flag without hitting walls.',
      '상하좌우로 밀어 벽을 피해 깃발까지 이동하세요.',
      '上下左右にスワイプして壁を避け、旗まで進む。',
    ],
  ),
  GameInfo(
    'gomoku',
    ['Five Stones', '오목', '五目並べ'],
    Genre.board,
    '●',
    [
      'Two players alternate placing stones. Make five in a row.',
      '두 사람이 번갈아 돌을 놓아 일렬로 5개를 만드세요.',
      '交互に石を置き、5つ並べる。',
    ],
    twoPlayers: true,
  ),
  GameInfo(
    'tic_tac_toe',
    ['Three Marks', '틱택토', '三目並べ'],
    Genre.board,
    '×',
    [
      'Two players place X and O. First with three in a line wins.',
      '두 사람이 X와 O를 번갈아 놓아 한 줄에 3개를 만드세요.',
      'XとOを交互に置き、3つ並べる。',
    ],
    twoPlayers: true,
  ),
  GameInfo(
    'connect4',
    ['Four Drop', '사목', '四目落とし'],
    Genre.board,
    '◉',
    [
      'Tap a column or swipe down to drop a disc. Four in a line wins.',
      '열을 누르거나 아래로 밀어 원판을 떨어뜨리세요. 일렬로 4개를 만드세요.',
      '列をタップまたは下へスワイプして石を落とす。4つ並べると勝利。',
    ],
    twoPlayers: true,
  ),
  GameInfo(
    'snake',
    ['Trail Snake', '트레일 스네이크', 'トレイルスネーク'],
    Genre.action,
    '➰',
    [
      'Swipe to steer the moving snake. Collect food, avoiding walls and its body.',
      '상하좌우로 밀어 뱀을 조종해 먹이를 먹고 벽과 몸을 피하세요.',
      '上下左右のスワイプでヘビを操作。餌を集め、壁と体を避ける。',
    ],
    live: true,
  ),
  GameInfo(
    'brick_breaker',
    ['Brick Bounce', '브릭 바운스', 'ブリックバウンス'],
    Genre.action,
    '▤',
    [
      'Drag left or right to move the paddle under the ball. Bounce it to clear bricks.',
      '손가락을 좌우로 밀어 공 아래에 패들을 옮기고 벽돌을 깨세요.',
      '左右にドラッグして球の下へパドルを動かし、レンガを消す。',
    ],
    live: true,
  ),
  GameInfo(
    'ball_sort',
    ['Marble Sort', '마블 정렬', 'マーブルソート'],
    Genre.logic,
    '⠿',
    [
      'Move one ball at a time onto matching balls or empty tubes.',
      '공을 하나씩 같은 색 공 또는 빈 용기로 옮기세요.',
      'ボールを1つずつ同色または空の容器へ。',
    ],
  ),
  GameInfo(
    'nuts_bolts',
    ['Bolt Workshop', '볼트 공방', 'ボルト工房'],
    Genre.logic,
    '⬡',
    [
      'Move one nut onto a matching nut or an empty bolt until sorted.',
      '너트를 같은 색 너트 또는 빈 볼트에 하나씩 옮겨 정렬하세요.',
      'ナットを同色または空のボルトに1個ずつ移動。',
    ],
  ),
  GameInfo(
    'dot_connect',
    ['Dot Trails', '점 잇기', 'ドットトレイル'],
    Genre.logic,
    '•',
    [
      'Select a colored endpoint and trace adjacent squares to its partner. Paths cannot cross.',
      '색 점을 선택하고 인접 칸을 따라 같은 색 점까지 이으세요. 경로는 교차할 수 없습니다.',
      '色付きの点から隣のマスをたどり同色の点へ。交差禁止。',
    ],
  ),
  GameInfo(
    'tangram',
    ['Shape Studio', '셰이프 스튜디오', 'シェイプスタジオ'],
    Genre.logic,
    '◢',
    [
      'Select and rotate a polygon piece, then place it on the silhouette without overlap.',
      '다각형을 선택·회전하고 겹치지 않게 실루엣을 채우세요.',
      'ピースを選択・回転し、重ならずシルエットを埋める。',
    ],
  ),
  GameInfo(
    'shikaku',
    ['Rectangle Patch', '사각 패치', '四角パッチ'],
    Genre.logic,
    '▭',
    [
      'Select two opposite corners of a rectangle containing exactly one clue of its area. Cover the board.',
      '직사각형의 양 모서리를 선택하세요. 단서 하나와 넓이가 일치해야 합니다.',
      '対角の2マスを選択。面積と同じ数字1つを含む長方形で全て覆う。',
    ],
  ),
  GameInfo(
    'one_stroke',
    ['One Trail', '한 붓 길', '一筆トレイル'],
    Genre.logic,
    '⤳',
    [
      'Visit each open square exactly once using adjacent steps.',
      '인접 칸으로 이동해 열린 모든 칸을 한 번씩 지나세요.',
      '隣のマスをつなぎ全ての空きマスを一度だけ通る。',
    ],
  ),
  GameInfo(
    'solitaire',
    ['Card Steps', '카드 스텝', 'カードステップ'],
    Genre.board,
    '♠',
    [
      'Golf solitaire: remove an exposed card one rank above or below the waste card. Draw when needed.',
      '골프 솔리테어: 공개 카드 중 기준 카드보다 1 큰 또는 작은 카드를 제거하세요. 필요하면 뽑으세요.',
      'ゴルフソリティア。捨て札の前後1ランクの公開札を除去。必要なら山札。',
    ],
  ),
  GameInfo(
    'mahjong',
    ['Jade Pairs', '제이드 페어', '翡翠ペア'],
    Genre.match,
    '麻',
    [
      'Match equal edge tiles with at least one free horizontal side.',
      '가로 한쪽이 열린 같은 타일을 짝지어 제거하세요.',
      '左右どちらかが空いた同じ牌をペアで消す。',
    ],
  ),
  GameInfo(
    'dice_merge',
    ['Dice Merge', '다이스 머지', 'ダイスマージ'],
    Genre.match,
    '⚄',
    [
      'Swap adjacent dice to connect 3 equal dice. Merge them to the next value.',
      '인접 주사위를 교환해 같은 주사위 3개를 다음 숫자로 합치세요.',
      '隣のサイコロを交換し同じ3個を次の数字に合体。',
    ],
  ),
  GameInfo(
    'ring_sort',
    ['Ring Tower', '링 타워', 'リングタワー'],
    Genre.logic,
    '◎',
    [
      'Move the top ring to a peg with a matching ring or an empty peg.',
      '위쪽 링을 같은 색 링 또는 빈 기둥으로 옮기세요.',
      '最上段のリングを同色または空の棒へ。',
    ],
  ),
  GameInfo(
    'checkers',
    ['Checkers', '체커', 'チェッカー'],
    Genre.board,
    '◍',
    [
      'Alternate moves diagonally. Jump enemy pieces to capture. Reach the far row to crown.',
      '대각선으로 이동하고 상대 말을 뛰어넘어 잡으세요. 반대 끝에서 킹이 됩니다.',
      '斜めに移動し相手を飛び越えて取る。最奥でキング。',
    ],
    twoPlayers: true,
  ),
  GameInfo(
    'othello',
    ['Reversi', '리버시', 'リバーシ'],
    Genre.board,
    '◐',
    [
      'Place a disc to surround and flip enemy discs. Most discs wins.',
      '상대 원판을 둘러싸 뒤집으세요. 더 많이 가진 쪽이 승리합니다.',
      '相手の石を挟んで裏返す。多い方が勝つ。',
    ],
    twoPlayers: true,
  ),
  GameInfo(
    'mancala',
    ['Seed Bowls', '씨앗 그릇', '種の器'],
    Genre.board,
    '◌',
    [
      'Choose a bowl on your side to distribute seeds counterclockwise. Collect as many as possible.',
      '자기 쪽 그릇을 선택해 반시계 방향으로 씨앗을 나누세요. 많이 모으면 승리합니다.',
      '自分の器から反時計回りに種を配り多く集める。',
    ],
    twoPlayers: true,
  ),
  GameInfo(
    'chess',
    ['Chess Tactics', '체스 전술', 'チェス戦術'],
    Genre.board,
    '♞',
    [
      'White to move: find the legal move that checkmates black in one.',
      '백 차례입니다. 한 수 체크메이트를 찾으세요.',
      '白の手番。1手でチェックメイトする。',
    ],
  ),
  GameInfo(
    'word_search',
    ['Word Grove', '워드 그로브', 'ワードグローブ'],
    Genre.logic,
    'Aa',
    [
      'Find English words by tapping their first and last letters in a straight line.',
      '영어 단어의 첫 글자와 끝 글자를 직선으로 선택하세요.',
      '英単語の最初と最後の文字を直線で選ぶ。',
    ],
  ),
  GameInfo(
    'word_connect',
    ['Letter Trails', '레터 트레일', 'レタートレイル'],
    Genre.logic,
    'abc',
    [
      'Trace neighboring letters to spell the English target words. Submit each word.',
      '인접 글자를 이어 영어 목표 단어를 만들고 제출하세요.',
      '隣接する文字をたどって英単語を作り送信。',
    ],
  ),
  GameInfo(
    'cross_sums',
    ['Cross Sums', '크로스 합계', 'クロスサム'],
    Genre.logic,
    '＋',
    [
      'Fill 1–9 to match each row and column sum without duplicates.',
      '중복 없이 1~9를 넣어 행·열의 합을 맞추세요.',
      '重複せず1〜9を入れ行列の合計を合わせる。',
    ],
  ),
  GameInfo(
    'number_fill',
    ['Number Path', '숫자 채우기', '数字の道'],
    Genre.logic,
    '123',
    [
      'Fill consecutive numbers so each number touches the next orthogonally.',
      '연속 숫자가 상하좌우로 맞닿도록 채우세요.',
      '連続した数字が上下左右に接するように入れる。',
    ],
  ),
  GameInfo(
    'lights',
    ['Lights Out', '라이트 토글', 'ライトアウト'],
    Genre.logic,
    '✦',
    [
      'Tap a light to toggle it and its neighbors. Turn every light off.',
      '조명을 누르면 자신과 이웃이 반전됩니다. 모두 끄세요.',
      '押すと自分と隣が反転。全て消灯する。',
    ],
  ),
  GameInfo(
    'sokoban',
    ['Crate Garden', '상자 밀기', '箱の庭'],
    Genre.logic,
    '▣',
    [
      'Swipe to push crates onto goals. You cannot pull a crate or push two at once.',
      '상하좌우로 밀어 상자를 목표에 놓으세요. 당기거나 두 개를 동시에 밀 수 없어요.',
      '上下左右にスワイプし箱を目標へ。引いたり2つ同時には押せない。',
    ],
  ),
  GameInfo(
    'bridges',
    ['Island Bridges', '섬 다리', '島の橋'],
    Genre.logic,
    '╫',
    [
      'Select two islands in a straight line to cycle 0–2 bridges. Match degrees; no crossing; connect all islands.',
      '직선으로 놓인 섬 두 개를 선택해 다리 0~2개를 만드세요. 숫자와 연결 수를 맞추고 모두 연결하세요.',
      '直線上の島2つで橋0〜2本。数字と本数を合わせ、交差せず全島をつなぐ。',
    ],
  ),
  GameInfo(
    'block_escape',
    ['Block Escape', '블록 탈출', 'ブロック脱出'],
    Genre.logic,
    '▰',
    [
      'Swipe a block along its allowed axis to free the red block through the right exit.',
      '블록을 움직일 수 있는 방향으로 밀어 빨간 블록을 오른쪽 출구로 빼세요.',
      'ブロックを動ける方向にスワイプし、赤いブロックを右出口へ。',
    ],
  ),
  GameInfo(
    'rotating_maze',
    ['Spin Maze', '회전 미로', '回転迷路'],
    Genre.logic,
    '⟳',
    [
      'Rotate the maze or swipe in four directions to reach the flag.',
      '미로를 회전하거나 상하좌우로 밀어서 깃발에 도달하세요.',
      '迷路を回転するか上下左右にスワイプして旗に到達。',
    ],
  ),
  GameInfo(
    'mirror',
    ['Mirror Light', '거울 광선', 'ミラーライト'],
    Genre.logic,
    '⟋',
    [
      'Tap mirrors to reflect the beam into the target.',
      '거울을 눌러 광선을 반사해 목표에 보내세요.',
      '鏡を回転し光線を目標へ導く。',
    ],
  ),
  GameInfo(
    'hex_merge',
    ['Hex Grove', '육각 합성', '六角マージ'],
    Genre.match,
    '⬢',
    [
      'Choose adjacent equal numbered hexagons to merge. Reach level 8.',
      '인접한 같은 숫자 육각형을 선택해 합체하세요. 8레벨을 만드세요.',
      '隣接する同数字の六角形を合体しレベル8へ。',
    ],
  ),
  GameInfo(
    'polygon_fill',
    ['Polygon Patch', '다각형 채우기', 'ポリゴンパッチ'],
    Genre.logic,
    '◆',
    [
      'Select a piece, rotate if needed, and fill the target silhouette.',
      '조각을 선택하고 필요하면 회전해 실루엣을 채우세요.',
      'ピースを選び必要に応じて回転し形を埋める。',
    ],
  ),
  GameInfo(
    'reaction',
    ['Quick Bloom', '퀵 블룸', 'クイックブルーム'],
    Genre.action,
    '⚡',
    [
      'Wait for the flower to light up, then tap it quickly. Complete five rounds.',
      '꽃이 빛나면 빠르게 누르세요. 5라운드를 완료하세요.',
      '花が光ったらすぐタップ。5ラウンド。',
    ],
    live: true,
  ),
  GameInfo(
    'rhythm',
    ['Beat Garden', '비트 가든', 'ビートガーデン'],
    Genre.action,
    '♫',
    [
      'Tap the highlighted lane as notes reach the bottom. Score 20 hits.',
      '노트가 아래에 닿을 때 해당 레인을 누르세요. 20회 맞추세요.',
      'ノーツが一番下に着いたときレーンを押す。20回成功。',
    ],
    live: true,
  ),
  GameInfo(
    'pinball',
    ['Pin Bounce', '핀 바운스', 'ピンバウンス'],
    Genre.action,
    '◈',
    [
      'Drag left or right to position the paddle and bounce the ball into bumpers. Score 100.',
      '좌우로 밀어 패들을 움직이고 범퍼에 공을 튕겨 100점을 얻으세요.',
      '左右にドラッグしてパドルを動かし、球をバンパーへ。100点を目指す。',
    ],
    live: true,
  ),
  GameInfo(
    'duel',
    ['Quick Duel', '퀵 듀얼', 'クイックデュエル'],
    Genre.action,
    '⚑',
    [
      'Two players wait for the signal. First to tap their side five times wins. Early taps lose the round.',
      '두 사람이 신호를 기다리다 자기 쪽을 누르세요. 먼저 5점이면 승리하며 성급한 탭은 패배입니다.',
      '合図を待ち自分の側をタップ。先に5点。早押しは失点。',
    ],
    twoPlayers: true,
    live: true,
  ),
  GameInfo(
    'driving',
    ['Switch Drive', '스위치 드라이브', 'スイッチドライブ'],
    Genre.action,
    '➤',
    [
      'Drag left or right or tap a lane to avoid obstacles. Survive 50 steps.',
      '좌우로 밀거나 차선을 눌러 장애물을 피해 50스텝을 버티세요.',
      '左右にドラッグするか車線をタップし、50ステップ生き残る。',
    ],
    live: true,
  ),
];
GameInfo gameById(String id) => games.firstWhere((g) => g.id == id);

