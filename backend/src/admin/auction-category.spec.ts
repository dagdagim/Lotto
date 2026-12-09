import { auctionCategorySlug } from './admin-auctions.service.js';

describe('auctionCategorySlug', () => {
  it('creates stable slugs from category names', () => {
    expect(auctionCategorySlug('Home & Coffee')).toBe('home_coffee');
    expect(auctionCategorySlug('Électronics')).toBe('electronics');
    expect(auctionCategorySlug('  Vintage Cars  ')).toBe('vintage_cars');
    expect(auctionCategorySlug('የቤት ዕቃዎች')).toBe('የቤት_ዕቃዎች');
  });

  it('returns an empty slug for names without ASCII letters or numbers', () => {
    expect(auctionCategorySlug('🔥')).toBe('');
  });
});
