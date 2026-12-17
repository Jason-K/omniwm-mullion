// Copies the public docs from the repository into the site, so docs/*.md
// stays the only copy. Runs before `astro dev` and `astro build`.
// Only the files listed in PAGES are published: the git-ignored review and
// plan files in docs/ never reach the site, not even in a local build.
import { readdir, readFile, rm, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const site = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const repo = path.dirname(site);
const out = path.join(site, 'src/content/docs');
const base = '/omniwm-mullion';
const github = 'https://github.com/olujicz/omniwm-mullion/blob/main';

// Repository file -> page slug. Optional title replaces the file's own H1;
// optional section takes only part of the file (from that H2 to the next
// listed stop).
const PAGES = [
	{ file: 'README.md', slug: 'install', title: 'Install', from: '## Install', to: '## Help and docs' },
	{ file: 'styles/mullion/README.md', slug: 'bar', title: "What's on the bar" },
	{ file: 'docs/options.md', slug: 'options' },
	{ file: 'docs/bar-size.md', slug: 'bar-size' },
	{ file: 'docs/optional-dependencies.md', slug: 'optional-dependencies' },
	{ file: 'docs/batteries.md', slug: 'batteries' },
	{ file: 'docs/noise-control.md', slug: 'noise-control' },
	{ file: 'docs/players.md', slug: 'players' },
	{ file: 'docs/dimmerly.md', slug: 'dimmerly' },
	{ file: 'docs/known-issues.md', slug: 'known-issues' },
	{ file: 'docs/upstream-bugs.md', slug: 'upstream-bugs' },
	{ file: 'CHANGELOG.md', slug: 'changelog' },
	{ file: 'docs/credits.md', slug: 'credits' },
];
const slugOf = new Map(PAGES.map((p) => [p.file, p.slug]));
// README.md links into its own sections; they all land on the install page.
slugOf.set('README.md', 'install');

const isExternal = (target) => /^[a-z]+:|^#|^\//i.test(target);

function rewriteTarget(target, sourceFile, isImage) {
	// The style's README uses full GitHub links (Community shows it on its own).
	if (target.startsWith(github + '/')) {
		const [file, hash] = target.slice(github.length + 1).split('#');
		const slug = slugOf.get(file);
		return slug ? base + '/' + slug + '/' + (hash ? '#' + hash : '') : target;
	}
	if (isExternal(target)) return target;
	const [file, hash] = target.split('#');
	const resolved = path.posix.normalize(path.posix.join(path.posix.dirname(sourceFile), file));
	if (isImage) return path.posix.relative('site/src/content/docs', resolved);
	const slug = slugOf.get(resolved);
	if (slug) return base + '/' + slug + '/' + (hash ? '#' + hash : '');
	return github + '/' + resolved + (hash ? '#' + hash : '');
}

function convert(page, text) {
	if (page.from) {
		const start = text.indexOf(page.from);
		const end = text.indexOf(page.to, start);
		if (start < 0 || end < 0) throw new Error(`${page.file}: section ${page.from} not found`);
		text = text.slice(start, end);
	}
	let title = page.title;
	const h1 = text.match(/^# (.+)\n/m);
	if (h1) {
		title ??= h1[1].trim();
		text = text.replace(h1[0], '');
	}
	if (!title) throw new Error(`${page.file}: no title`);
	if (/\]\(\/Users\//.test(text)) throw new Error(`${page.file}: links to a local path`);
	text = text
		.replace(/(!?)\[([^\]]*)\]\(([^)\s]+)\)/g, (_, bang, label, target) =>
			`${bang}[${label}](${rewriteTarget(target, page.file, bang === '!')})`)
		.replace(/<img src="([^"]+)"/g, (_, target) => `<img src="${rewriteTarget(target, page.file, true)}"`);
	return `---\ntitle: ${JSON.stringify(title)}\neditUrl: ${github.replace('/blob/', '/edit/')}/${page.file}\n---\n\n${text.trim()}\n`;
}

// Generated pages are .md; hand-written ones (the landing page) are .mdx.
for (const name of await readdir(out)) {
	if (name.endsWith('.md')) await rm(path.join(out, name));
}
for (const page of PAGES) {
	const text = await readFile(path.join(repo, page.file), 'utf8');
	await writeFile(path.join(out, page.slug + '.md'), convert(page, text));
}
console.log(`sync-docs: ${PAGES.length} pages`);
