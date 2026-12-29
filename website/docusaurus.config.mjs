// The docs site for the pgvector images. The pages are in website/docs.
//
// Built pages load nothing from other sites: no analytics, no outside fonts,
// and search runs in the browser from an index made at build time.
//
// .github/workflows/docs.yml passes the published address in DOCS_SITE_URL and
// DOCS_BASE_PATH. A local build uses the defaults below.
import { themes } from "prism-react-renderer";

const REPO_URL = "https://github.com/jonathanmcohen/pgvector";
const url = process.env.DOCS_SITE_URL || "http://localhost:3000";
const path = (process.env.DOCS_BASE_PATH || "").replace(/^\/+|\/+$/g, "");
const baseUrl = path ? `/${path}/` : "/";

/** @type {import('@docusaurus/types').Config} */
const config = {
  title: "pgvector on Alpine",
  tagline: "Postgres images with pgvector built in",
  url,
  baseUrl,
  trailingSlash: false,
  favicon: "logo.svg",
  onBrokenLinks: "throw",
  onBrokenAnchors: "throw",
  onDuplicateRoutes: "throw",
  markdown: {
    format: "detect",
    hooks: { onBrokenMarkdownLinks: "throw", onBrokenMarkdownImages: "throw" },
  },
  presets: [
    [
      "classic",
      /** @type {import('@docusaurus/preset-classic').Options} */
      ({
        docs: {
          routeBasePath: "/",
          sidebarPath: "./sidebars.mjs",
          editUrl: `${REPO_URL}/edit/main/website/`,
        },
        blog: false,
        pages: false,
        theme: { customCss: "./src/css/custom.css" },
      }),
    ],
  ],
  themes: [
    [
      "@easyops-cn/docusaurus-search-local",
      {
        hashed: true,
        indexBlog: false,
        indexPages: false,
        docsRouteBasePath: "/",
        language: ["en"],
        highlightSearchTermsOnTargetPage: false,
      },
    ],
  ],
  themeConfig:
    /** @type {import('@docusaurus/preset-classic').ThemeConfig} */
    ({
      colorMode: { respectPrefersColorScheme: true },
      navbar: {
        title: "pgvector on Alpine",
        logo: { alt: "", src: "logo.svg" },
        items: [{ href: REPO_URL, label: "GitHub", position: "right" }],
      },
      footer: {
        links: [
          { label: "Source", href: REPO_URL },
          { label: "Releases", href: `${REPO_URL}/releases` },
          { label: "Issues", href: `${REPO_URL}/issues` },
          { label: "The pgvector project", href: "https://github.com/pgvector/pgvector" },
        ],
        copyright: "These images are not made by the pgvector or Postgres projects.",
      },
      prism: {
        theme: themes.github,
        darkTheme: themes.dracula,
        additionalLanguages: ["bash", "yaml", "sql"],
      },
    }),
};

export default config;
