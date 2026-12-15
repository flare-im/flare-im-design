// Convert SVG endpoint arcs on a unit circle, then map the cubics back to the ellipse.
function arc(emit, x, y, rx, ry, rotation, large, sweep, endX, endY) {
  if (x === endX && y === endY) return;
  if (!rx || !ry) return emit("L", endX, endY);
  const cos = Math.cos(rotation * Math.PI / 180);
  const sin = Math.sin(rotation * Math.PI / 180);
  const dx = (x - endX) / 2, dy = (y - endY) / 2;
  let u = (cos * dx + sin * dy) / rx, v = (cos * dy - sin * dx) / ry;
  const scale = Math.max(1, Math.hypot(u, v));
  rx *= scale;
  ry *= scale;
  u /= scale;
  v /= scale;
  const factor = (large === sweep ? -1 : 1) * Math.sqrt(Math.max(0, 1 / (u * u + v * v) - 1));
  const cx = factor * v, cy = -factor * u;
  const project = (a, b) => [
    (x + endX) / 2 + rx * (a + cx) * cos - ry * (b + cy) * sin,
    (y + endY) / 2 + rx * (a + cx) * sin + ry * (b + cy) * cos,
  ];
  let angle = Math.atan2(v - cy, u - cx);
  let span = Math.atan2(-v - cy, -u - cx) - angle;
  if (sweep && span < 0) span += 2 * Math.PI;
  if (!sweep && span > 0) span -= 2 * Math.PI;
  const count = Math.ceil(Math.abs(span) / (Math.PI / 2));
  const step = span / count, k = (4 / 3) * Math.tan(step / 4);
  for (let i = 1; i <= count; i++) {
    const a = Math.cos(angle), b = Math.sin(angle);
    angle += step;
    const c = Math.cos(angle), d = Math.sin(angle);
    emit("C", ...project(a - k * b, b + k * a), ...project(c + k * d, d - k * c),
      ...(i === count ? [endX, endY] : project(c, d)));
  }
}

function shape([tag, attrs]) {
  const { x = 0, y = 0, x1 = 0, y1 = 0, x2 = 0, y2 = 0, cx = 0, cy = 0, width, height, r } =
    Object.fromEntries(Object.entries(attrs).map(([key, value]) => [key, Number(value)]));
  switch (tag) {
    case "path": return attrs.d;
    case "line": return `M${x1} ${y1} L${x2} ${y2}`;
    case "polygon": return `M${attrs.points} Z`;
    case "polyline": return `M${attrs.points}`;
    case "circle":
    case "ellipse": {
      const rx = r ?? Number(attrs.rx), ry = r ?? Number(attrs.ry);
      const half = `A${rx} ${ry} 0 0 1`;
      return `M${cx + rx} ${cy} ${half} ${cx - rx} ${cy} ${half} ${cx + rx} ${cy} Z`;
    }
    case "rect": {
      const rx = Math.min(width / 2, attrs.rx ?? attrs.ry ?? 0);
      const ry = Math.min(height / 2, attrs.ry ?? attrs.rx ?? 0);
      const right = x + width, bottom = y + height;
      if (!rx || !ry) return `M${x} ${y} H${right} V${bottom} H${x} Z`;
      const corner = `A${rx} ${ry} 0 0 1`;
      return `M${x + rx} ${y} H${right - rx} ${corner} ${right} ${y + ry}
        V${bottom - ry} ${corner} ${right - rx} ${bottom} H${x + rx} ${corner} ${x} ${bottom - ry}
        V${y + ry} ${corner} ${x + rx} ${y} Z`;
    }
    default: throw new Error(`Unsupported Lucide node: ${tag}`);
  }
}

export function iconPath(node) {
  let input = shape(node).trim();
  const number = (flag = false) => {
    const match = input.match(flag ? /^[01]/ : /^[+-]?(?:\d+\.?\d*|\.\d+)(?:e[+-]?\d+)?/i);
    if (!match || !Number.isFinite(+match[0])) throw new Error(`Invalid path near "${input}"`);
    input = input.slice(match[0].length).replace(/^[\s,]+/, "");
    return +match[0];
  };
  const output = [];
  const emit = (cmd, ...args) => output.push(cmd, ...args.map(n => Number(n.toFixed(6))));
  let x = 0, y = 0, startX, startY, command, cubic, quad;
  if (!/^[Mm]/.test(input)) throw new Error(`Missing moveto in "${input}"`);
  while (input) {
    if (/^[a-z]/i.test(input)) {
      command = input[0];
      input = input.slice(1).trimStart();
    }
    const op = command.toUpperCase();
    const point = () => [number() + (op === command ? 0 : x), number() + (op === command ? 0 : y)];
    const reflect = (control) => control ? [2 * x - control[0], 2 * y - control[1]] : [x, y];
    let end, nextCubic, nextQuad;
    if (op === "M") {
      end = point();
      [startX, startY] = end;
      emit("M", ...end);
      command = command === "M" ? "L" : "l";
    } else if (op === "Z") {
      end = [startX, startY];
      emit("Z");
      command = "";
    } else if (op === "C" || op === "S") {
      const first = op === "C" ? point() : reflect(cubic);
      nextCubic = point();
      end = point();
      emit("C", ...first, ...nextCubic, ...end);
    } else if (op === "Q" || op === "T") {
      nextQuad = op === "Q" ? point() : reflect(quad);
      end = point();
      const control = (p, i) => (p + 2 * nextQuad[i]) / 3;
      emit("C", ...[x, y].map(control), ...end.map(control), ...end);
    } else if (op === "A") {
      const rx = number(), ry = number(), rotation = number(), large = number(true), sweep = number(true);
      end = point();
      arc(emit, x, y, rx, ry, rotation, large, sweep, ...end);
    } else {
      if (op === "L") end = point();
      else if (op === "H") end = [number() + (command === "h" ? x : 0), y];
      else if (op === "V") end = [x, number() + (command === "v" ? y : 0)];
      else throw new Error(`Invalid command "${command}" near "${input}"`);
      emit("L", ...end);
    }
    [x, y] = end;
    cubic = nextCubic;
    quad = nextQuad;
  }
  return output.join(" ");
}
