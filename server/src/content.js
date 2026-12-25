import { createHash } from 'node:crypto';
import { load } from 'cheerio';
import sanitizeHtml from 'sanitize-html';

export const families = ['three-phase', 'conventional', 'emu-memu', 'traffic'];
export const sections = ['quick', 'faults', 'equipment', 'circuits', 'brakes', 'instructions', 'reference'];
export const mediaId = (bytes) => createHash('sha256').update(bytes).digest('hex');
const mediaPath = /^media\/[0-9a-f]{64}$/;
const articlePath = /^article\/(?:[a-z0-9_.~-]|%[0-9a-f]{2}){1,210}\.html?$/i;

export function cleanContent(html) {
  return sanitizeHtml(html, {
    allowedTags: ['h2', 'h3', 'h4', 'h5', 'p', 'ul', 'ol', 'li', 'dl', 'dt', 'dd', 'br', 'hr',
      'b', 'strong', 'em', 'i', 'u', 's', 'sub', 'sup', 'blockquote', 'table', 'thead', 'tbody',
      'tfoot', 'tr', 'th', 'td', 'caption', 'img', 'a', 'div'],
    allowedAttributes: {
      a: ['href', 'title'], img: ['src', 'alt'], ol: ['start', 'type'], li: ['value'],
      td: ['rowspan', 'colspan'], th: ['rowspan', 'colspan'],
    },
    allowProtocolRelative: false,
    transformTags: {
      a: (_tag, attributes) => ({
        tagName: 'a', attribs: mediaPath.test(attributes.href || '') || articlePath.test(attributes.href || '') ? attributes : {},
      }),
      img: (_tag, attributes) => ({
        tagName: 'img', attribs: mediaPath.test(attributes.src || '') ? attributes : {},
      }),
    },
    exclusiveFilter: (element) => element.tag === 'img' && !element.attribs.src,
  }).trim();
}

export function searchableText(html) {
  const $ = load(html, {}, false);
  $('br').replaceWith(' ');
  $('li, p, h2, h3, h4, h5, td, th, div').each((_, element) => $(element).append(' '));
  $('img').each((_, element) => $(element).replaceWith($('<span>').text(' ' + ($(element).attr('alt') || '') + ' ')));
  return $.root().text().replace(/\s+/g, ' ').trim();
}

export function titleKey(text) {
  return text.normalize('NFKC').toLowerCase()
    .replace(/([\p{L}\p{M}])([0-9])/gu, '$1 $2')
    .replace(/([0-9])([\p{L}\p{M}])/gu, '$1 $2')
    .replace(/[^\p{L}\p{M}\p{N}]+/gu, ' ').trim();
}
