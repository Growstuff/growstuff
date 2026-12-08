const speciesByCategory = {
  dog: 'Canis lupus familiaris',
  cat: 'Felis catus',
  chicken: 'Gallus gallus domesticus',
  turkey: 'Meleagris gallopavo',
  duck: 'Anas platyrhynchos domesticus',
  goose: 'Anser anser domesticus',
  guinea_pig: 'Cavia porcellus',
  sheep: 'Ovis aries',
  horse: 'Equus caballus',
  goat: 'Capra hircus',
  pig: 'Sus scrofa domesticus',
  cattle: 'Bos taurus',
  rabbit: 'Oryctolagus cuniculus domesticus',
  donkey: 'Equus asinus',
  alpaca: 'Vicugna pacos',
  llama: 'Lama glama',
  quail: 'Coturnix japonica',
  guinea_fowl: 'Numida meleagris',
  pigeon: 'Columba livia domestica',
  ferret: 'Mustela putorius furo',
};

export function initDomesticatedAnimals(root = document) {
  const categories = root.querySelectorAll('input[name="domesticated_animal[category]"]');
  const species = root.querySelector('#domesticated_animal_species');
  if (!categories.length || !species) return;

  // Some boxes are only for some kinds of animal (data-only-for), or for all but some (data-not-for).
  const conditional = Array.from(root.querySelectorAll('[data-only-for], [data-not-for]'));
  const offeredFor = (element, value) => {
    if (element.dataset.onlyFor) return element.dataset.onlyFor.split(' ').includes(value);
    return !element.dataset.notFor.split(' ').includes(value);
  };
  const showOptions = (value) => {
    conditional.forEach((element) => {
      const offered = offeredFor(element, value);
      const newlyOffered = offered && element.hidden;
      element.hidden = !offered;
      if (!offered) element.querySelectorAll('input[type="checkbox"]').forEach((box) => { box.checked = false; });
      // An option marked checked by default is ticked when its kind of animal is first chosen, not on every change.
      if (newlyOffered && 'checkedByDefault' in element.dataset) {
        element.querySelectorAll('input[type="checkbox"]').forEach((box) => { box.checked = true; });
      }
    });
  };

  const selected = Array.from(categories).find((category) => category.checked);
  let previousDefault = speciesByCategory[selected?.value] || '';
  categories.forEach((category) => {
    category.addEventListener('change', () => {
      if (!category.checked) return;
      showOptions(category.value);
      const nextDefault = speciesByCategory[category.value] || '';
      // Keep a member's own species name, including when editing an animal.
      if (!species.value.trim() || species.value === previousDefault) {
        species.value = nextDefault;
        species.dispatchEvent(new Event('input', {bubbles: true}));
      }
      previousDefault = nextDefault;
    });
  });
}

document.addEventListener('DOMContentLoaded', () => initDomesticatedAnimals());
