.pragma library

// Boxes are { name, x, y, w, h, ... } in logical pixels. Every layout returned here has no overlaps, and no gaps:
// the pointer can't cross those.

const minShared = 100;

function overlaps(a, b) {
  return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
}

// Positions along a shared edge: the wanted one (or an aligned one within snap), and those next to each other box
function along(pos, size, edge, obstacles, snap) {
  const shared = Math.min(minShared, size, edge.size);
  const clamp = value => Math.max(edge.pos - size + shared, Math.min(edge.pos + edge.size - shared, value));
  const aligned = [edge.pos, edge.pos + edge.size - size, Math.round(edge.pos + (edge.size - size) / 2)];
  const snapped = aligned.filter(value => Math.abs(value - pos) < snap).sort((a, b) => Math.abs(a - pos) - Math.abs(b - pos));
  const values = [snapped[0] ?? pos];
  for (const obstacle of obstacles)
    values.push(obstacle.pos - size, obstacle.pos + obstacle.size);
  return values.map(clamp);
}

// The free spot nearest to where the box is that shares an edge with a placed one
function place(box, placed, snap) {
  const rows = placed.map(other => ({ pos: other.y, size: other.h }));
  const columns = placed.map(other => ({ pos: other.x, size: other.w }));
  let best = null;
  let bestDistance = Infinity;
  const consider = (x, y) => {
    const spot = Object.assign({}, box, { x, y });
    const distance = Math.hypot(x - box.x, y - box.y);
    if (distance < bestDistance && !placed.some(other => overlaps(spot, other))) {
      best = spot;
      bestDistance = distance;
    }
  };
  placed.forEach((other, i) => {
    for (const y of along(box.y, box.h, rows[i], rows, snap)) {
      consider(other.x - box.w, y);
      consider(other.x + other.w, y);
    }
    for (const x of along(box.x, box.w, columns[i], columns, snap)) {
      consider(x, other.y - box.h);
      consider(x, other.y + other.h);
    }
  });
  return best;
}

// Keeps the anchor where it is and pulls the others against it, the ones that move least first
function settle(boxes, anchor) {
  const placed = [anchor];
  let rest = boxes.filter(box => box.name !== anchor.name);
  while (rest.length > 0) {
    let next = null;
    let nextDistance = Infinity;
    for (const box of rest) {
      const spot = place(box, placed, 0);
      const distance = Math.hypot(spot.x - box.x, spot.y - box.y);
      if (distance < nextDistance) {
        next = spot;
        nextDistance = distance;
      }
    }
    placed.push(next);
    rest = rest.filter(box => box.name !== next.name);
  }
  return boxes.map(box => placed.find(other => other.name === box.name));
}

function moved(boxes, name, x, y, snap) {
  const box = boxes.find(box => box.name === name);
  const others = boxes.filter(box => box.name !== name);
  return settle(boxes, place(Object.assign({}, box, { x: Math.round(x), y: Math.round(y) }), others, snap));
}

// One step in a direction; where another display is in the way, on to the first spot past it
function nudged(boxes, name, dx, dy) {
  const box = boxes.find(box => box.name === name);
  const others = boxes.filter(box => box.name !== name);
  const reach = boxes.reduce((sum, box) => sum + box.w + box.h, 0);
  for (let steps = 1; steps * Math.hypot(dx, dy) <= reach; steps++) {
    const spot = place(Object.assign({}, box, { x: box.x + dx * steps, y: box.y + dy * steps }), others, 0);
    if ((spot.x - box.x) * dx + (spot.y - box.y) * dy > 0)
      return settle(boxes, spot);
  }
  return boxes;
}

function resized(boxes, name, size) {
  const box = boxes.find(box => box.name === name);
  const shifted = boxes.map(other => Object.assign({}, other, {
    x: other.x >= box.x + box.w ? other.x + size.w - box.w : other.x,
    y: other.y >= box.y + box.h ? other.y + size.h - box.h : other.y
  }));
  return settle(shifted, Object.assign({}, box, size));
}

// Top left at 0,0: XWayland can't handle negative coordinates
function normalized(boxes) {
  const minX = Math.min(...boxes.map(box => box.x));
  const minY = Math.min(...boxes.map(box => box.y));
  return boxes.map(box => Object.assign({}, box, { x: box.x - minX, y: box.y - minY }));
}
