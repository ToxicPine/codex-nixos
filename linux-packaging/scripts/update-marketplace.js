#!/usr/bin/env node

const fs = require("fs");
const path = require("path");

const [marketplacePath, pluginName, state] = process.argv.slice(2);
if (!marketplacePath || pluginName !== "computer-use" || !["present", "absent"].includes(state)) {
  console.error("Usage: update-marketplace.js <marketplace.json> computer-use <present|absent>");
  process.exit(2);
}

let marketplace = { plugins: [] };
if (fs.existsSync(marketplacePath)) {
  marketplace = JSON.parse(fs.readFileSync(marketplacePath, "utf8"));
}

const plugins = (marketplace.plugins ?? []).filter((plugin) => plugin.name !== pluginName);
if (state === "present") {
  plugins.push({
    name: pluginName,
    source: {
      source: "local",
      path: "./plugins/computer-use",
    },
    policy: {
      installation: "AVAILABLE",
      authentication: "ON_INSTALL",
    },
    category: "Productivity",
  });
}

marketplace.plugins = plugins;
fs.mkdirSync(path.dirname(marketplacePath), { recursive: true });
fs.writeFileSync(marketplacePath, `${JSON.stringify(marketplace, null, 2)}\n`);
