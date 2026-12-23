// node tools/icons/glyphs.js   then   lune run tools/icons/bake glyphs
// Draws the flat, one-colour icons used by the menus and the garage. Each is white shapes with black cut out of
// them on a 64 x 64 grid; brightness becomes opacity, and the game tints them. Needs Chrome or Edge for the drawing.
// Writes assets/roblox/Glyphs.png (to look at), build/icons/glyphs.raw (opacity only) and glyphs.json (names).
const fs = require('fs'), os = require('os'), path = require('path'), zlib = require('zlib');
const { execFileSync } = require('child_process');
const { pathToFileURL } = require('url');

const CELL = 128, COLUMNS = 8, WIDTH = 1024, HEIGHT = 768;
const k = 'fill="#000"'; // cut away
const line = (d, w, c = '#fff') => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`;
const solid = (d, w = 3) => `<path d="${d}" stroke="#fff" stroke-width="${w}" stroke-linejoin="round"/>`;
const wheel = (x, y) => `<circle cx="${x}" cy="${y}" r="9" ${k}/><circle cx="${x}" cy="${y}" r="6.6"/><circle cx="${x}" cy="${y}" r="2.4" ${k}/>`;
const parcel = (x, y, w, h) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="3"/><rect x="${x + w / 2 - 3}" y="${y}" width="6" height="${h * 0.42}" ${k}/>`;
const person = (x, y, s) => `<g transform="translate(${x} ${y}) scale(${s})"><circle cy="-14" r="9"/><path d="M-16 15C-16 4-9-1 0-1S16 4 16 15C16 17 15 18 13 18H-13C-15 18-16 17-16 15Z"/></g>`;

const GLYPHS = {
  car: `<path d="M2 42V37C2 34 4 32 7 31.500L17 29.500C25 22 31 19.500 39 19.500C47 19.500 52 22.500 57 28.500L59.500 29.500C61.500 30.500 62 32 62 34V42C62 44.500 61 46 58 46H6C3 46 2 44.500 2 42Z"/>
    <path d="M24.500 29.500C29 25 32.500 23.200 37 23.100V29.500Z" ${k}/><path d="M40.500 23.100C45.500 23.200 48.500 25 51.500 29.500H40.500Z" ${k}/>${wheel(16, 45.5)}${wheel(48, 45.5)}`,
  wrench: `<g transform="rotate(45 32 32)"><circle cx="32" cy="14" r="13"/><path d="M27 -2H37V11A5 5 0 0 1 27 11Z" ${k}/><rect x="26" y="22" width="12" height="38" rx="6"/><circle cx="32" cy="53" r="2.6" ${k}/></g>`,
  spray: `<rect x="24" y="28" width="26" height="32" rx="4"/><path d="M27 25C27 20 31 18 37 18S47 20 47 25Z"/><rect x="32" y="9" width="10" height="7" rx="2"/>
    <rect x="24" y="37" width="26" height="4" ${k}/><circle cx="23" cy="12.5" r="2.8"/><circle cx="14" cy="7" r="2.8"/><circle cx="14" cy="18" r="2.8"/>`,
  wing: `<rect x="5" y="15" width="54" height="8" rx="3"/><rect x="3" y="11" width="6" height="19" rx="2.5"/><rect x="55" y="11" width="6" height="19" rx="2.5"/>
    <path d="M18 23H25L23 38H16Z"/><path d="M46 23H39L41 38H48Z"/><path d="M6 50C6 42 10 38 18 38H46C54 38 58 42 58 50V51C58 53 57 54 55 54H9C7 54 6 53 6 51Z"/>
    <rect x="11" y="44" width="11" height="4" rx="2" ${k}/><rect x="42" y="44" width="11" height="4" rx="2" ${k}/>`,
  cash: `<rect x="4" y="15" width="56" height="34" rx="5"/><circle cx="32" cy="32" r="9" ${k}/><circle cx="32" cy="32" r="5"/><circle cx="13" cy="32" r="2.8" ${k}/><circle cx="51" cy="32" r="2.8" ${k}/>`,
  lock: `${line('M21 30V20A11 11 0 0 1 43 20V30', 6)}<rect x="12" y="28" width="40" height="30" rx="6"/><circle cx="32" cy="40" r="4.2" ${k}/><rect x="30" y="41" width="4" height="9" rx="2" ${k}/>`,
  none: `<circle cx="32" cy="32" r="22" fill="none" stroke="#fff" stroke-width="6"/>${line('M17 47L47 17', 6)}`,
  sliders: [[15, 42], [32, 21], [49, 38]].map(([y, x]) => `${line(`M7 ${y}H57`, 5)}<circle cx="${x}" cy="${y}" r="9" ${k}/><circle cx="${x}" cy="${y}" r="6.4"/>`).join(''),
  box: `<rect x="5" y="9" width="54" height="14" rx="3.5"/><path d="M9 27H55V51C55 54 53 56 50 56H14C11 56 9 54 9 51Z"/><rect x="24" y="32" width="16" height="5" rx="2.5" ${k}/>`,
  gift: `${line('M32 19C22 19 17 16 17 11.5S26 5 32 19C38 5 47 7 47 11.5S42 19 32 19', 4.5)}<rect x="5" y="19" width="54" height="13" rx="3.5"/><path d="M9 36H55V54C55 57 53 59 50 59H14C11 59 9 57 9 54Z"/><rect x="29" y="19" width="6" height="40" ${k}/>`,
  trophy: `${line('M17 14H8C8 24 12 29 19 30M47 14H56C56 24 52 29 45 30', 4.5)}<path d="M16 7H48V24C48 34 41 40 32 40S16 34 16 24Z"/><rect x="28.5" y="38" width="7" height="11"/><path d="M18 57C18 51 22 48 28 48H36C42 48 46 51 46 57Z"/>`,
  depot: `${solid('M7 26L32 9L57 26V55H7Z', 5)}<path d="M16 32H48V60H16Z" ${k}/><rect x="20" y="36" width="24" height="5" rx="1"/><rect x="20" y="44" width="24" height="5" rx="1"/><rect x="20" y="52" width="24" height="5.5" rx="1"/>`,
  cart: `${line('M5 10H12L20 43H51', 5.5)}${solid('M17 18H57L52 35H21Z')}<circle cx="24" cy="53" r="5"/><circle cx="47" cy="53" r="5"/>`,
  flame: `<path d="M35 4C37 16 52 22 52 39C52 51 43 60 32 60S12 51 12 39C12 31 16 25 21 20C22 25 24 28 28 29C26 19 29 10 35 4Z"/><path d="M32 54C26 54 22.5 50 22.5 45C22.5 39 28 37 31 31C37 36 41.5 40 41.5 45.5C41.5 51 37 54 32 54Z" ${k}/>`,
  nitro: solid('M37 6L13 36H29L25 58L51 26H34Z', 5),
  flag: `${line('M12 7V58', 5.5)}<path d="M17 9C26 5 33 14 42 11C47 9.500 51 9 56 10V38C47 36 42 42 33 39C27 37 22 36 17 38Z"/>`,
  friends: `${person(43, 29, 0.86)}<g stroke="#000" stroke-width="7">${person(24, 34, 1.1)}</g>${person(24, 34, 1.1)}`,
  express: `<rect x="25" y="3" width="14" height="7" rx="2.5"/>${line('M50 14L54 18', 5)}<circle cx="32" cy="36" r="23"/>${line('M32 23V37L40 42', 5, '#000')}`,
  truck: `<rect x="3" y="14" width="36" height="31" rx="3.500"/><path d="M42 23H51C53 23 54 24 55 25.500L60 33C61 34.500 61 35 61 37V42C61 44 60 45 58 45H42Z"/><path d="M47 27.500H51.500L55.500 34H47Z" ${k}/>${wheel(17, 46)}${wheel(49, 46)}`,
  crown: `${solid('M8 18L20 29L32 11L44 29L56 18L51 43H13Z', 4)}<rect x="11" y="48" width="42" height="7" rx="3"/>`,
  multi: `${parcel(19, 6, 26, 23)}${parcel(4, 33, 26, 23)}${parcel(34, 33, 26, 23)}`,
  fragile: `<path d="M15 5H49C51 24 45 35 32 35S13 24 15 5Z"/><path d="M33 5L28 14L35 19L30 27" fill="none" stroke="#000" stroke-width="4" stroke-linejoin="round"/><rect x="29" y="33" width="6" height="20"/><rect x="17" y="52" width="30" height="7" rx="3.500"/>`,
  safe: `<path d="M32 4L55 12V30C55 45 45 55 32 60C19 55 9 45 9 30V12Z"/>${line('M21 32L29 40L44 24', 6, '#000')}`,
  refresh: `${line('M52 34A20 20 0 1 1 45 17', 6)}${solid('M48 6V22H33Z', 4)}`,
  tyre: `<circle cx="32" cy="32" r="27"/><circle cx="32" cy="32" r="17" ${k}/>${[0, 72, 144, 216, 288].map(a => `<rect x="29" y="17" width="6" height="15" transform="rotate(${a} 32 32)"/>`).join('')}<circle cx="32" cy="32" r="6"/><circle cx="32" cy="32" r="2.4" ${k}/>`,
  siren: `<path d="M16 44V34C16 25 23 18 32 18S48 25 48 34V44Z"/><rect x="9" y="47" width="46" height="10" rx="3.500"/>${line('M32 5V10M11 13L15 17M53 13L49 17', 5)}${line('M25 35C25 30 28 27 32 27', 4, '#000')}`,
  chart: `<rect x="6" y="38" width="13" height="19" rx="3"/><rect x="25.500" y="26" width="13" height="31" rx="3"/><rect x="45" y="10" width="13" height="47" rx="3"/>`,
  rain: `<path d="M17 40C9 40 4 35 4 28.500S9 17 16 17C18 9 25 5 32 5C41 5 48 11 49 19C56 19 60 24 60 29.500S56 40 49 40Z"/>${line('M18 48L15 57M33 48L30 57M48 48L45 57', 5)}`,
  check: line('M10 34L25 49L54 17', 9),
  raider: `<path d="M32 4C46 4 54 15 54 30C54 47 45 60 32 60S10 47 10 30C10 15 18 4 32 4Z"/><path d="M15 27C20 22 27 23 32 27C37 23 44 22 49 27C49 34 45 37 40 37C36 37 34 35 32 33C30 35 28 37 24 37C19 37 15 34 15 27Z" ${k}/><circle cx="24" cy="30" r="3"/><circle cx="40" cy="30" r="3"/>`,
  letter: `<path d="M5 20L32 38L59 20V47C59 50 57 52 54 52H10C7 52 5 50 5 47Z"/><path d="M8 12H56C58 12 59 13 59 15L32 33L5 15C5 13 6 12 8 12Z"/>`,
  jobs: `${line('M23 18V13C23 10.500 24.500 9 27 9H37C39.500 9 41 10.500 41 13V18', 5)}<rect x="5" y="17" width="54" height="38" rx="5"/><rect x="5" y="34" width="54" height="3.500" ${k}/><rect x="26" y="30" width="12" height="11" rx="2.500" ${k}/><rect x="28.500" y="32.500" width="7" height="6" rx="1.500"/>`,
  cross: line('M15 15L49 49M49 15L15 49', 8),
  warn: `${solid('M32 10L58 54H6Z', 7)}${line('M32 25V38', 6, '#000')}<circle cx="32" cy="47.500" r="3.600" ${k}/>`,
  info: `<circle cx="32" cy="32" r="26"/>${line('M32 30V45', 6, '#000')}<circle cx="32" cy="19.500" r="3.800" ${k}/>`,
  heart: solid('M32 55C14 41 8 33 8 24C8 15 14 10 20.500 10C26 10 30 13 32 17C34 13 38 10 43.500 10C50 10 56 15 56 24C56 33 50 41 32 55Z', 4),
  medal: `<path d="M12 4H25L34 24H22Z"/><path d="M52 4H39L30 24H42Z"/><circle cx="32" cy="42" r="21" ${k}/><circle cx="32" cy="42" r="18"/><path d="M32 31L35.200 38L42.700 38.800L37.100 43.900L38.700 51.300L32 47.500L25.300 51.300L26.900 43.900L21.300 38.800L28.800 38Z" ${k}/>`,
  book: `<path d="M30 14C24 9 15 8 5 9V50C15 49 24 50 30 55Z"/><path d="M34 14C40 9 49 8 59 9V50C49 49 40 50 34 55Z"/>`,
  tag: `${solid('M8 9H31L57 35L35 57L8 31Z', 6)}<circle cx="19" cy="20" r="5" ${k}/>`,
  bulb: `<path d="M32 4C44 4 52 13 52 23C52 31 47 35 44 39C42.500 41 42 43 42 45H22C22 43 21.500 41 20 39C17 35 12 31 12 23C12 13 20 4 32 4Z"/><rect x="22" y="48" width="20" height="5" rx="2.500"/><rect x="25" y="55.500" width="14" height="5" rx="2.500"/>`,
  rocket: `<g transform="rotate(45 32 32)"><path d="M32 0C41 8 43 18 43 27V43H21V27C21 18 23 8 32 0Z"/><path d="M18 29V49L8 53V42C8 36 12 31 18 29Z"/><path d="M46 29V49L56 53V42C56 36 52 31 46 29Z"/><circle cx="32" cy="22" r="5.500" ${k}/><path d="M25 47H39L32 64Z"/></g>`,
  courier: `${line('M38 17H46L51 42', 5)}<rect x="6" y="13" width="21" height="17" rx="3"/><path d="M6 33H29C33 33 34 36 35 39H43L47 31H53L51 45H28A10 10 0 0 0 8 45H4C4 39 4 36 6 33Z"/>${wheel(18, 48)}${wheel(51, 48)}`,
  pin: `<path d="M32 3C45 3 54 12.500 54 24.500C54 38 41 49 32 61C23 49 10 38 10 24.500C10 12.500 19 3 32 3Z"/><circle cx="32" cy="24.500" r="8.500" ${k}/>`,
  clock: `<circle cx="32" cy="32" r="27"/>${line('M32 16V33L43 39', 5.5, '#000')}`,
  star: solid('M32 7L39.600 23.500L57 25.500L44 37.500L47.700 55L32 46.200L16.300 55L20 37.500L7 25.500L24.400 23.500Z', 4),
};

const names = Object.keys(GLYPHS);
if (names.length > COLUMNS * HEIGHT / CELL) throw new Error('the sheet is full');
const cells = names.map((name, i) => `<svg x="${i % COLUMNS * CELL}" y="${Math.floor(i / COLUMNS) * CELL}" width="${CELL}" height="${CELL}" viewBox="-3 -3 70 70" fill="#fff">${GLYPHS[name]}</svg>`);
const page = `<!DOCTYPE html><style>html,body{margin:0;background:#000;overflow:hidden}svg{display:block}</style><svg xmlns="http://www.w3.org/2000/svg" width="${WIDTH}" height="${HEIGHT}">${cells.join('')}</svg>`;

const browser = [
  process.env.CHROME, 'C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/usr/bin/google-chrome', '/usr/bin/chromium',
].find(p => p && fs.existsSync(p));
if (!browser) throw new Error('set CHROME to the path of Chrome or Edge');
const work = fs.mkdtempSync(path.join(os.tmpdir(), 'glyphs-'));
fs.writeFileSync(path.join(work, 'sheet.html'), page);
const shot = path.join(work, 'sheet.png');
execFileSync(browser, ['--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1', `--user-data-dir=${path.join(work, 'profile')}`,
  `--window-size=${WIDTH},${HEIGHT + 200}`, `--screenshot=${shot}`, pathToFileURL(path.join(work, 'sheet.html')).href], { stdio: 'ignore', timeout: 60000 });

// just enough PNG to read the picture back: 8 bits a channel, not interlaced
function readPng(file) {
  const b = fs.readFileSync(file), data = [];
  let w, h, channels;
  for (let at = 8; at < b.length;) {
    const size = b.readUInt32BE(at), type = b.toString('latin1', at + 4, at + 8), body = b.subarray(at + 8, at + 8 + size);
    if (type === 'IHDR') {
      [w, h] = [body.readUInt32BE(0), body.readUInt32BE(4)];
      channels = { 2: 3, 6: 4 }[body[9]];
      if (body[8] !== 8 || !channels || body[12]) throw new Error('unexpected kind of PNG');
    } else if (type === 'IDAT') data.push(body);
    at += size + 12;
  }
  const raw = zlib.inflateSync(Buffer.concat(data)), stride = w * channels, out = Buffer.alloc(stride * h);
  for (let y = 0; y < h; y++) {
    const filter = raw[y * (stride + 1)];
    for (let x = 0; x < stride; x++) {
      const at = y * stride + x, a = x >= channels ? out[at - channels] : 0, up = y ? out[at - stride] : 0, c = y && x >= channels ? out[at - stride - channels] : 0;
      const p = a + up - c, pa = Math.abs(p - a), pb = Math.abs(p - up), pc = Math.abs(p - c);
      const guess = [0, a, up, (a + up) >> 1, pa <= pb && pa <= pc ? a : pb <= pc ? up : c][filter];
      out[at] = raw[y * (stride + 1) + 1 + x] + guess;
    }
  }
  return { w, h, channels, out };
}
const png = readPng(shot);
if (png.w !== WIDTH || png.h < HEIGHT) throw new Error(`the picture came out ${png.w} x ${png.h}`);
const alpha = Buffer.alloc(WIDTH * HEIGHT);
for (let i = 0; i < alpha.length; i++) alpha[i] = png.out[i * png.channels];

// a white picture with that opacity, for uploading or looking at
function chunk(type, body) {
  const head = Buffer.from(type, 'latin1'), out = Buffer.alloc(body.length + 12);
  out.writeUInt32BE(body.length, 0); head.copy(out, 4); body.copy(out, 8);
  let c = ~0;
  for (const v of out.subarray(4, body.length + 8)) { c ^= v; for (let i = 0; i < 8; i++) c = c >>> 1 ^ (c & 1 ? 0xEDB88320 : 0); }
  out.writeUInt32BE(~c >>> 0, body.length + 8);
  return out;
}
const rows = Buffer.alloc((WIDTH * 4 + 1) * HEIGHT, 255);
for (let y = 0; y < HEIGHT; y++) {
  rows[y * (WIDTH * 4 + 1)] = 0;
  for (let x = 0; x < WIDTH; x++) rows[y * (WIDTH * 4 + 1) + 4 + x * 4] = alpha[y * WIDTH + x];
}
const head = Buffer.alloc(13);
head.writeUInt32BE(WIDTH, 0); head.writeUInt32BE(HEIGHT, 4); head.set([8, 6, 0, 0, 0], 8);
const root = path.join(__dirname, '../..');
fs.mkdirSync(path.join(root, 'build/icons'), { recursive: true });
fs.writeFileSync(path.join(root, 'assets/roblox/Glyphs.png'), Buffer.concat([Buffer.from('89504e470d0a1a0a', 'hex'), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(rows, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
fs.writeFileSync(path.join(root, 'build/icons/glyphs.raw'), alpha);
fs.writeFileSync(path.join(root, 'build/icons/glyphs.json'), JSON.stringify(names));
try { fs.copyFileSync(shot, path.join(root, 'build/icons/glyphs_preview.png')); fs.rmSync(work, { recursive: true, force: true }); } catch { /* the browser may still hold its profile */ }
console.log(`drew ${names.length} glyphs`);
