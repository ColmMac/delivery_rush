// node tests/uishots.js  -> build/ui/*.png (approximate: Montserrat stands in for Gotham)
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const dir = path.join(__dirname, '../build/ui');
const rgb = (c, t = 0) => `rgba(${c[0]},${c[1]},${c[2]},${1 - t})`;
const weight = f => /Black/.test(f) ? 900 : /Bold/.test(f) ? 700 : /Medium/.test(f) ? 500 : 400;
function node(n, inList) {
  if (!Array.isArray(n.children)) n.children = [];
  const p = n.props;
  if (n.class === 'ScreenGui') {
    if (p.Enabled === false) return '';
    return `<div style="position:absolute;inset:0;z-index:${p.DisplayOrder || 0}">${n.children.map(c => node(c)).join('')}</div>`;
  }
  if (!p.Size || p.Visible === false) return '';
  const get = c => n.children.find(x => x.class === c);
  const list = get('UIListLayout'), corner = get('UICorner'), stroke = get('UIStroke'), pad = get('UIPadding'), sc = get('UIScale');
  const [sx, ox, sy, oy] = p.Size, [px, qx, py, qy] = p.Position || [0, 0, 0, 0], [ax, ay] = p.AnchorPoint || [0, 0];
  let s = `box-sizing:border-box;width:calc(${sx * 100}% + ${ox}px);height:calc(${sy * 100}% + ${oy}px);`;
  s += inList ? `position:relative;flex:none;order:${p.LayoutOrder || 0};` : `position:absolute;left:calc(${px * 100}% + ${qx}px);top:calc(${py * 100}% + ${qy}px);`;
  s += `transform-origin:${ax * 100}% ${ay * 100}%;transform:${inList ? '' : `translate(${-ax * 100}%,${-ay * 100}%)`} rotate(${p.Rotation || 0}deg) scale(${sc ? sc.props.Scale : 1});z-index:${p.ZIndex || 1};`;
  if (p.BackgroundColor3 && p.BackgroundTransparency < 1) s += `background:${rgb(p.BackgroundColor3, p.BackgroundTransparency)};`;
  if (corner) s += `border-radius:${corner.props.CornerRadius[1]}px;`;
  if (stroke && stroke.props.ApplyStrokeMode === 'Border') s += `box-shadow:0 0 0 ${stroke.props.Thickness}px ${rgb(stroke.props.Color, stroke.props.Transparency)};`;
  if (p.ClipsDescendants || n.class === 'ScrollingFrame') s += 'overflow:hidden;';
  if (pad) s += `padding:${pad.props.PaddingTop[1]}px ${pad.props.PaddingRight[1]}px ${pad.props.PaddingBottom[1]}px ${pad.props.PaddingLeft[1]}px;`;
  if (list) s += `display:flex;gap:${list.props.Padding[1]}px;flex-direction:${list.props.FillDirection === 'Horizontal' ? 'row' : 'column'};` +
    (list.props.FillDirection === 'Horizontal' ? `justify-content:${{ Left: 'flex-start', Center: 'center', Right: 'flex-end' }[list.props.HorizontalAlignment]};` : `align-items:${{ Left: 'flex-start', Center: 'center', Right: 'flex-end' }[list.props.HorizontalAlignment]};`);
  let text = '';
  if (/^Text/.test(n.class) && p.Text) {
    const align = { Left: 'flex-start', Center: 'center', Right: 'flex-end' }[p.TextXAlignment], v = { Top: 'flex-start', Center: 'center', Bottom: 'flex-end' }[p.TextYAlignment];
    let t = p.RichText ? p.Text.replace(/<font size="(\d+)">/g, (_, z) => `<span style="font-size:${z * 0.86}px">`).replace(/<\/font>/g, '</span>') : p.Text.replace(/&/g, '&amp;').replace(/</g, '&lt;');
    const wrap = p.TextWrapped ? 'white-space:pre-wrap' : p.TextTruncate === 'AtEnd' ? 'white-space:pre;overflow:hidden;text-overflow:ellipsis' : 'white-space:pre';
    // in a row, a label as wide as its words
    const wide = inList && p.AutomaticSize === 'X';
    if (wide) s = s.replace(/width:calc\([^)]*\)/, 'width:auto');
    text = `<div style="${wide ? 'height:100%' : 'position:absolute;inset:0'};display:flex;justify-content:${align};align-items:${v};"><span style="${wrap};max-width:${p.TextTruncate === 'AtEnd' || p.TextWrapped ? '100%' : 'none'};text-align:${p.TextXAlignment};font-size:${p.TextSize * 0.86}px;line-height:1.15;font-weight:${weight(p.Font || '')};color:${rgb(p.TextColor3, p.TextTransparency)}">${t}</span></div>`;
  }
  if (n.class === 'ViewportFrame') {
    const img = path.join(dir, `car_${p.Text}.png`);
    text = fs.existsSync(img) ? `<img src="data:image/png;base64,${fs.readFileSync(img).toString('base64')}" style="width:100%;height:100%;object-fit:contain">` : `<div style="color:#789;font-size:11px;display:grid;place-items:center;height:100%">[3D ${p.Text}]</div>`;
  }
  return `<div style="${s}">${text}${n.children.map(c => node(c, !!list)).join('')}</div>`;
}
(async () => {
  const b = await chromium.launch(), only = process.argv.slice(2);
  const font = w => `@font-face{font-family:M;font-weight:${w};src:url(data:font/woff2;base64,${fs.readFileSync(path.join(process.env.FONT_DIR, `montserrat-latin-${w}-normal.woff2`)).toString('base64')})}`;
  const fonts = process.env.FONT_DIR ? [500, 700, 900].map(font).join('') : '';
  const back = path.join(__dirname, '../assets/previews/city_town.jpg');
  const bg = fs.existsSync(back) ? `url(data:image/jpeg;base64,${fs.readFileSync(back).toString('base64')}) center/cover` : '#7aa';
  await Promise.all(fs.readdirSync(dir).filter(f => f.endsWith('.json') && (!only.length || only.some(o => f.startsWith(o)))).map(async f => {
    const d = JSON.parse(fs.readFileSync(path.join(dir, f)));
    const page = await b.newPage({ viewport: { width: d.size[0], height: d.size[1] }, deviceScaleFactor: d.size[0] < 1000 ? 1.5 : 1 });
    await page.setContent(`<style>${fonts}*{margin:0}body{overflow:hidden;font-family:M,'Noto Color Emoji',sans-serif;background:${bg}}</style>${d.tree.children.map(c => node(c)).join('')}`);
    await page.waitForTimeout(150);
    await page.screenshot({ path: path.join(dir, f.replace('.json', '.png')) });
  }));
  await b.close();
})();
