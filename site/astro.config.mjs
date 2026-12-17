// @ts-check
import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';
import { readFileSync } from 'node:fs';

// The latest version, from the first heading in CHANGELOG.md.
const version = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8').match(/^## (\S+)/m)?.[1];
const preview = 'https://raw.githubusercontent.com/olujicz/omniwm-mullion/main/styles/mullion/previews/meeting-card.png';

export default defineConfig({
	site: 'https://olujicz.github.io',
	base: '/omniwm-mullion',
	devToolbar: { enabled: false },
	// The pages show screenshots that live beside the style, outside site/.
	vite: { server: { fs: { allow: ['..'] } } },
	integrations: [
		starlight({
			title: 'Mullion',
			logo: { src: './src/assets/logo.svg' },
			favicon: '/favicon.svg',
			head: [
				{ tag: 'meta', attrs: { property: 'og:image', content: preview } },
				{ tag: 'meta', attrs: { name: 'twitter:card', content: 'summary_large_image' } },
			],
			description: 'A slim Liquid Glass bar for OmniWM, in native macOS colours.',
			social: [{ icon: 'github', label: 'GitHub', href: 'https://github.com/olujicz/omniwm-mullion' }],
			lastUpdated: false,
			customCss: ['./src/styles/macos.css'],
			expressiveCode: { styleOverrides: { borderRadius: '14px' } },
			sidebar: [
				{ label: 'Get started', items: ['install', 'bar'] },
				{ label: 'Set up', items: ['options', 'bar-size', 'optional-dependencies'] },
				{ label: 'Features', items: ['batteries', 'noise-control', 'players', 'dimmerly'] },
				{ label: 'Help', items: ['known-issues', 'upstream-bugs'] },
				{ label: 'Project', items: [{ slug: 'changelog', badge: version }, 'credits'] },
			],
		}),
	],
});
