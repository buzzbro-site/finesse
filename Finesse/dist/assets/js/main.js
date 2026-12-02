/* FINESSE - site interactions (no dependencies) */
(function () {
  'use strict';

  var reduceMotion = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  /* Sticky header state */
  var header = document.querySelector('.site-header');
  function onScroll() { if (header) header.classList.toggle('is-scrolled', window.scrollY > 10); }
  onScroll();
  window.addEventListener('scroll', onScroll, { passive: true });

  /* Mobile navigation */
  var toggle = document.querySelector('.nav-toggle');
  var nav = document.getElementById('site-nav');
  function setNav(open) {
    if (!nav || !toggle) return;
    nav.classList.toggle('is-open', open);
    toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
    document.body.classList.toggle('nav-open', open);
  }
  if (toggle) toggle.addEventListener('click', function () { setNav(!nav.classList.contains('is-open')); });
  document.addEventListener('click', function (e) {
    if (document.body.classList.contains('nav-open') && !nav.contains(e.target) && !toggle.contains(e.target)) setNav(false);
  });

  /* Dropdowns (click/tap toggle; hover handled in CSS on desktop) */
  var dropdownItems = document.querySelectorAll('.has-dropdown');
  function closeDropdowns(except) {
    dropdownItems.forEach(function (li) {
      if (li === except) return;
      li.classList.remove('is-open');
      var b = li.querySelector('.dropdown-toggle');
      if (b) b.setAttribute('aria-expanded', 'false');
    });
  }
  document.querySelectorAll('.dropdown-toggle').forEach(function (btn) {
    btn.addEventListener('click', function (e) {
      e.stopPropagation();
      var li = btn.closest('.has-dropdown');
      var open = !li.classList.contains('is-open');
      closeDropdowns(li);
      li.classList.toggle('is-open', open);
      btn.setAttribute('aria-expanded', open ? 'true' : 'false');
    });
  });
  document.addEventListener('click', function (e) { if (!e.target.closest('.has-dropdown')) closeDropdowns(); });
  document.addEventListener('keydown', function (e) {
    if (e.key === 'Escape') { closeDropdowns(); setNav(false); }
  });

  /* Brand slider */
  var slider = document.querySelector('.brand-slider');
  if (slider) {
    var slides = slider.querySelectorAll('.slide');
    var dots = slider.querySelectorAll('.slider-dots button');
    var current = 0, timer = null, DURATION = 7000;
    slider.style.setProperty('--slide-ms', DURATION + 'ms');

    var show = function (i) {
      current = (i + slides.length) % slides.length;
      slides.forEach(function (s, n) {
        var active = n === current;
        s.classList.toggle('is-active', active);
        s.setAttribute('aria-hidden', active ? 'false' : 'true');
        if ('inert' in s) s.inert = !active;
      });
      dots.forEach(function (d, n) {
        d.setAttribute('aria-selected', 'false');
        if (n === current) { void d.offsetWidth; d.setAttribute('aria-selected', 'true'); }
      });
    };
    var stop = function () { clearInterval(timer); timer = null; };
    var start = function () {
      if (reduceMotion) { slider.classList.add('is-static'); return; }
      stop();
      timer = setInterval(function () { show(current + 1); }, DURATION);
    };
    var go = function (i) { show(i); start(); };

    slider.querySelector('[data-slide-prev]').addEventListener('click', function () { go(current - 1); });
    slider.querySelector('[data-slide-next]').addEventListener('click', function () { go(current + 1); });
    dots.forEach(function (d, n) { d.addEventListener('click', function () { go(n); }); });
    slider.addEventListener('mouseenter', function () { slider.classList.add('is-paused'); stop(); });
    slider.addEventListener('mouseleave', function () { slider.classList.remove('is-paused'); go(current); });
    slider.addEventListener('focusin', function () { slider.classList.add('is-paused'); stop(); });
    slider.addEventListener('keydown', function (e) {
      if (e.key === 'ArrowRight') go(current + 1);
      if (e.key === 'ArrowLeft') go(current - 1);
    });
    var touchX = null;
    slider.addEventListener('touchstart', function (e) { touchX = e.touches[0].clientX; }, { passive: true });
    slider.addEventListener('touchend', function (e) {
      if (touchX === null) return;
      var dx = e.changedTouches[0].clientX - touchX;
      if (Math.abs(dx) > 50) go(current + (dx < 0 ? 1 : -1));
      touchX = null;
    });
    document.addEventListener('visibilitychange', function () { if (document.hidden) stop(); else start(); });
    show(0);
    start();
  }

  /* Reveal on scroll */
  var revealEls = document.querySelectorAll('[data-reveal]');
  if ('IntersectionObserver' in window && !reduceMotion) {
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (entry.isIntersecting) { entry.target.classList.add('is-visible'); io.unobserve(entry.target); }
      });
    }, { threshold: 0.12, rootMargin: '0px 0px -6% 0px' });
    revealEls.forEach(function (el) { io.observe(el); });
  } else {
    revealEls.forEach(function (el) { el.classList.add('is-visible'); });
  }

  /* Enquiry forms */
  document.querySelectorAll('form[data-enquiry]').forEach(function (form) {
    var status = form.querySelector('.form-status');
    var setStatus = function (msg, type) {
      status.textContent = msg;
      status.className = 'form-status' + (type ? ' is-' + type : '');
    };
    form.addEventListener('submit', function (e) {
      e.preventDefault();
      form.querySelectorAll('.field').forEach(function (f) { f.classList.remove('is-invalid'); });
      if (!form.checkValidity()) {
        form.querySelectorAll(':invalid').forEach(function (el) {
          var f = el.closest('.field'); if (f) f.classList.add('is-invalid');
        });
        var first = form.querySelector(':invalid'); if (first) first.focus();
        setStatus('Please fill in the required fields marked with *.', 'error');
        return;
      }
      var endpoint = form.getAttribute('action');
      if (!endpoint || endpoint === '#') {
        setStatus('This form is not connected yet. Please contact the FINESSE team directly through the details on our Contact page.', 'info');
        return;
      }
      var btn = form.querySelector('[type="submit"]');
      btn.disabled = true;
      setStatus('Sending your enquiry…', 'info');
      fetch(endpoint, { method: 'POST', body: new FormData(form), headers: { Accept: 'application/json' } })
        .then(function (res) {
          if (!res.ok) throw new Error('Request failed');
          form.reset();
          setStatus('Thank you. Your enquiry has been sent to the FINESSE team.', 'success');
        })
        .catch(function () {
          setStatus('Sorry, your enquiry could not be sent. Please try again or contact us directly.', 'error');
        })
        .then(function () { btn.disabled = false; });
    });
  });

  /* Current year */
  document.querySelectorAll('[data-year]').forEach(function (el) { el.textContent = new Date().getFullYear(); });
})();
