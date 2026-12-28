document.getElementById('sibling-script').textContent = 'sibling script ran';

fetch(new URL('results.json', document.currentScript.src))
  .then(response => response.json())
  .then(results => document.getElementById('sibling-data').textContent = results.summary);
