// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails

function scheduleAutoDismissMessages() {
  document.querySelectorAll("[data-auto-dismiss]").forEach((message) => {
    window.setTimeout(() => {
      message.hidden = true;
    }, Number(message.dataset.autoDismiss));
  });
}

function initializePage() {
  scheduleAutoDismissMessages();
}

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", initializePage, { once: true });
} else {
  initializePage();
}
