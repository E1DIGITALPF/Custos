(function () {
  var addressEl = document.getElementById("donation-address");
  var button = document.getElementById("copy-address");
  var status = document.getElementById("copy-status");
  if (!addressEl || !button) return;

  function setStatus(text) {
    if (status) status.textContent = text;
  }

  function copyFallback(text) {
    var range = document.createRange();
    range.selectNodeContents(addressEl);
    var selection = window.getSelection();
    selection.removeAllRanges();
    selection.addRange(range);
    try {
      return document.execCommand("copy");
    } catch (err) {
      return false;
    }
  }

  button.addEventListener("click", function () {
    var text = addressEl.textContent.trim();
    var copied = button.getAttribute("data-copied") || "Copied";
    var failed = button.getAttribute("data-copy-failed") || "Select the address and copy it";

    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(
        function () {
          setStatus(copied);
        },
        function () {
          setStatus(copyFallback(text) ? copied : failed);
        }
      );
      return;
    }

    setStatus(copyFallback(text) ? copied : failed);
  });
})();
