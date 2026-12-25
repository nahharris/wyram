// Draw the same six-colour source grid that the Windows build embeds.
const palette = {
  K: "#2e1414", L: "#ffe3b8", M: "#e3a86e",
  D: "#b45f38", A: "#ffb735", O: "#cc6b08",
};

async function drawSixpeak() {
  const response = await fetch("./sixpeak.txt");
  if (!response.ok) throw new Error("Sixpeak sprite unavailable");
  const rows = (await response.text()).trim().split(/\r?\n/);
  const sprite = document.createElement("canvas");
  sprite.width = sprite.height = 72;
  const context = sprite.getContext("2d");
  rows.forEach((row, y) => {
    for (let x = 0; x < row.length; x++) {
      if (row[x] === ".") continue;
      context.fillStyle = palette[row[x]];
      context.fillRect(x, y + 12, 1, 1);
    }
  });
  const image = sprite.toDataURL();
  document.querySelector("link[rel=icon]").href = image;
  document.querySelector("#sixpeak").src = image;
}

drawSixpeak().catch(console.warn);
