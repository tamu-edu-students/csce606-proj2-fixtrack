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
  updateClosureConfirmationVisibility();
}

function updateClosureConfirmationVisibility() {
  document.querySelectorAll(".ticket-status-update").forEach((panel) => {
    const select = panel.querySelector('select[name="status"]');
    const confirmation = panel.querySelector("[data-closure-confirmation]");
    if (select && confirmation) confirmation.hidden = select.value !== "closed";
  });
}

document.addEventListener("change", (event) => {
  if (!(event.target instanceof HTMLSelectElement) || event.target.name !== "status") return;

  const confirmation = event.target
    .closest(".ticket-status-update")
    ?.querySelector("[data-closure-confirmation]");
  if (confirmation) confirmation.hidden = event.target.value !== "closed";
});

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", initializePage, { once: true });
} else {
  initializePage();
}
