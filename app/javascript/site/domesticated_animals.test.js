import {beforeEach, describe, expect, it} from 'vitest';
import {initDomesticatedAnimals} from './domesticated_animals';

describe('initDomesticatedAnimals', () => {
  let species;

  const selectCategory = (value) => {
    const category = document.querySelector(`input[value="${value}"]`);
    category.checked = true;
    category.dispatchEvent(new Event('change', {bubbles: true}));
  };

  beforeEach(() => {
    document.body.innerHTML = `
      ${[
        'dog', 'cat', 'chicken', 'turkey', 'duck', 'goose', 'guinea_pig', 'sheep', 'horse', 'goat', 'pig', 'cattle',
        'rabbit', 'donkey', 'alpaca', 'llama', 'quail', 'guinea_fowl', 'pigeon', 'ferret', 'other',
      ].map((category) => `
        <input type="radio" name="domesticated_animal[category]" value="${category}">
      `).join('')}
      <input id="domesticated_animal_species">
      <div id="dairy" data-only-for="goat cattle sheep" hidden>
        <input type="checkbox" id="dairy-box">
      </div>
      <div id="eggs" data-only-for="chicken duck goose" data-checked-by-default hidden>
        <input type="checkbox" id="eggs-box">
      </div>
      <div id="fibre" data-only-for="sheep alpaca llama goat rabbit" hidden>
        <input type="checkbox" id="fibre-box">
      </div>
      <div id="meat" data-not-for="dog cat">
        <input type="checkbox" id="meat-box">
      </div>`;
    species = document.getElementById('domesticated_animal_species');
  });

  describe('when selecting a category', () => {
    beforeEach(() => initDomesticatedAnimals());

    it.each([
      ['dog', 'Canis lupus familiaris'],
      ['cat', 'Felis catus'],
      ['chicken', 'Gallus gallus domesticus'],
      ['turkey', 'Meleagris gallopavo'],
      ['duck', 'Anas platyrhynchos domesticus'],
      ['goose', 'Anser anser domesticus'],
      ['guinea_pig', 'Cavia porcellus'],
      ['sheep', 'Ovis aries'],
      ['horse', 'Equus caballus'],
      ['goat', 'Capra hircus'],
      ['pig', 'Sus scrofa domesticus'],
      ['cattle', 'Bos taurus'],
      ['rabbit', 'Oryctolagus cuniculus domesticus'],
      ['donkey', 'Equus asinus'],
      ['alpaca', 'Vicugna pacos'],
      ['llama', 'Lama glama'],
      ['quail', 'Coturnix japonica'],
      ['guinea_fowl', 'Numida meleagris'],
      ['pigeon', 'Columba livia domestica'],
      ['ferret', 'Mustela putorius furo'],
      ['other', ''],
    ])('prefills the scientific name for %s', (value, scientificName) => {
      selectCategory(value);
      expect(species.value).toBe(scientificName);
    });

    it('updates a previous suggestion', () => {
      selectCategory('dog');
      selectCategory('cat');
      expect(species.value).toBe('Felis catus');
    });

    it('clears the suggested species when choosing other', () => {
      selectCategory('sheep');
      selectCategory('other');
      expect(species.value).toBe('');
    });

    it('preserves a custom species when choosing other', () => {
      species.value = 'Lama glama';
      selectCategory('other');
      expect(species.value).toBe('Lama glama');
    });

    it('preserves a custom species', () => {
      selectCategory('turkey');
      species.value = 'Meleagris ocellata';
      selectCategory('chicken');
      expect(species.value).toBe('Meleagris ocellata');
    });

    it('fills a species that has been cleared', () => {
      selectCategory('cat');
      species.value = '';
      selectCategory('dog');
      expect(species.value).toBe('Canis lupus familiaris');
    });
  });

  describe('when editing an animal', () => {
    beforeEach(() => {
      document.querySelector('input[value="turkey"]').checked = true;
      species.value = 'Meleagris ocellata';
      initDomesticatedAnimals();
    });

    it('leaves the saved species unchanged on load', () => {
      expect(species.value).toBe('Meleagris ocellata');
    });

    it('preserves the saved custom species after changing category', () => {
      selectCategory('chicken');
      expect(species.value).toBe('Meleagris ocellata');
    });
  });

  describe('the dairy option', () => {
    let dairy;

    beforeEach(() => {
      initDomesticatedAnimals();
      dairy = document.getElementById('dairy');
    });

    it.each(['goat', 'cattle', 'sheep'])('is offered for %s', (value) => {
      selectCategory(value);
      expect(dairy.hidden).toBe(false);
    });

    it('is not offered for other kinds of animal', () => {
      selectCategory('goat');
      selectCategory('chicken');
      expect(dairy.hidden).toBe(true);
    });

    it('is cleared when no longer offered', () => {
      selectCategory('cattle');
      document.getElementById('dairy-box').checked = true;
      selectCategory('pig');
      expect(document.getElementById('dairy-box').checked).toBe(false);
    });
  });

  describe('the lays eggs option', () => {
    let eggs;

    beforeEach(() => {
      initDomesticatedAnimals();
      eggs = document.getElementById('eggs');
    });

    it.each(['chicken', 'duck', 'goose'])('is offered for %s', (value) => {
      selectCategory(value);
      expect(eggs.hidden).toBe(false);
    });

    it('is not offered for other kinds of animal', () => {
      selectCategory('sheep');
      expect(eggs.hidden).toBe(true);
    });

    it('is ticked when a bird is first chosen', () => {
      selectCategory('chicken');
      expect(document.getElementById('eggs-box').checked).toBe(true);
    });

    it('is left as it was when changing to another bird', () => {
      selectCategory('chicken');
      document.getElementById('eggs-box').checked = false;
      selectCategory('duck');
      expect(document.getElementById('eggs-box').checked).toBe(false);
    });

    it('is cleared when no longer offered', () => {
      selectCategory('chicken');
      selectCategory('sheep');
      expect(document.getElementById('eggs-box').checked).toBe(false);
    });
  });

  describe('the fibre option', () => {
    let fibre;

    beforeEach(() => {
      initDomesticatedAnimals();
      fibre = document.getElementById('fibre');
    });

    it.each(['sheep', 'alpaca', 'llama', 'goat', 'rabbit'])('is offered for %s', (value) => {
      selectCategory(value);
      expect(fibre.hidden).toBe(false);
    });

    it.each(['cattle', 'chicken', 'dog'])('is not offered for %s', (value) => {
      selectCategory(value);
      expect(fibre.hidden).toBe(true);
    });

    it('is cleared when no longer offered', () => {
      selectCategory('sheep');
      document.getElementById('fibre-box').checked = true;
      selectCategory('pig');
      expect(document.getElementById('fibre-box').checked).toBe(false);
    });
  });

  describe('the meat option', () => {
    let meat;

    beforeEach(() => {
      initDomesticatedAnimals();
      meat = document.getElementById('meat');
    });

    it.each(['chicken', 'pig', 'goat'])('is offered for %s', (value) => {
      selectCategory(value);
      expect(meat.hidden).toBe(false);
    });

    it.each(['dog', 'cat'])('is not offered for %s', (value) => {
      selectCategory(value);
      expect(meat.hidden).toBe(true);
    });

    it('is cleared when no longer offered', () => {
      selectCategory('rabbit');
      document.getElementById('meat-box').checked = true;
      selectCategory('dog');
      expect(document.getElementById('meat-box').checked).toBe(false);
    });
  });

  describe('without an animal form', () => {
    it('does not require the form fields', () => {
      document.body.innerHTML = '';
      expect(() => initDomesticatedAnimals()).not.toThrow();
    });
  });
});
