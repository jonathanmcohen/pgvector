// The sidebar, in reading order. Each id is a file in website/docs.
/** @type {import('@docusaurus/plugin-content-docs').SidebarsConfig} */
export default {
  docs: [
    "index",
    "docker-compose",
    "tags",
    "upgrading",
    "verify",
    "troubleshooting",
    { type: "category", label: "Behind the scenes", collapsed: false, items: ["how-updates-work", "maintaining"] },
  ],
};
