/* Notes index (/notes): By type / By stage toggle (?view=, replaceState) and search over
   titles + excerpts. Without JS both views render, type first. Markup: pages/notes.md. */
(function () {
  var root = document.querySelector('[data-notes]');
  if (!root) return;
  var all = function (s) { return root.querySelectorAll(s); };
  var input = root.querySelector('#notes-search'), empty = root.querySelector('[data-empty]');
  var current = 'type';

  function show(view, save) {
    if (view !== 'stage') view = 'type';
    current = view;
    root.setAttribute('data-js-view', view);
    all('[data-view]').forEach(function (el) { el.hidden = el.dataset.view !== view; });
    all('[data-view-btn]').forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.viewBtn === view)); });
    syncWraps();
    if (save) {
      var params = new URLSearchParams(location.search);
      params.set('view', view);
      history.replaceState(null, '', location.pathname + '?' + params);
    }
  }

  // Shelf table wraps ship with role="region" + tabindex="0" so they stay keyboard-scrollable
  // without JS. Drop both where the table fits, so there are no dead Tab stops (#84).
  function syncWraps() {
    all('.notes-table-wrap').forEach(function (w) {
      if (w.offsetParent === null) return; // hidden view: measure when it is shown
      if (w.scrollWidth > w.clientWidth) {
        w.setAttribute('role', 'region');
        w.setAttribute('tabindex', '0');
      } else {
        w.removeAttribute('role');
        w.removeAttribute('tabindex');
      }
    });
  }

  function filter() {
    var q = input.value.trim().toLowerCase();
    all('[data-item]').forEach(function (it) { it.hidden = !!q && it.dataset.search.indexOf(q) === -1; });
    all('[data-group]').forEach(function (g) { g.hidden = !!q && !g.querySelector('[data-item]:not([hidden])'); });
    // Start here cards sit outside both views, so count them too (#80).
    // Count distinct notes: in the stage view a Start here note also sits in its plot.
    var seen = {};
    all('[data-view="' + current + '"] [data-item]:not([hidden]) a[href], .start-here [data-item]:not([hidden]) a[href]').forEach(function (a) { seen[a.getAttribute('href')] = true; });
    var shown = Object.keys(seen).length;
    // Live region (#86): say how many match, and give a next step when nothing does.
    var typed = input.value.trim();
    if (!q) empty.textContent = '';
    else if (!shown) empty.textContent = 'No notes match “' + typed + '”. Try a shorter word, a stage like “sprout”, or the Rolodex for single terms.';
    else empty.textContent = shown + (shown === 1 ? ' note matches' : ' notes match') + ' “' + typed + '”.';
  }

  all('[data-view-btn]').forEach(function (b) {
    b.addEventListener('click', function () { show(b.dataset.viewBtn, true); filter(); });
  });
  input.addEventListener('input', filter);
  var resizeTimer;
  window.addEventListener('resize', function () { clearTimeout(resizeTimer); resizeTimer = setTimeout(syncWraps, 150); });
  all('[data-js-only]').forEach(function (el) { el.hidden = false; });
  all('[data-no-js]').forEach(function (el) { el.hidden = true; });
  show(new URLSearchParams(location.search).get('view'), false);
})();
