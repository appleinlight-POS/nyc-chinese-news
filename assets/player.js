(function () {
  var a = document.querySelector('.player audio');
  if (!a || !('mediaSession' in navigator)) return;
  try {
    var artwork = a.dataset.cover;
    navigator.mediaSession.metadata = new MediaMetadata({
      title: a.dataset.title || document.title,
      artist: '纽约华人社区新闻播报',
      album: a.dataset.date || '',
      artwork: artwork ? [{ src: artwork, sizes: '1400x1400', type: 'image/jpeg' }] : []
    });
    navigator.mediaSession.setActionHandler('play', function () { a.play(); });
    navigator.mediaSession.setActionHandler('pause', function () { a.pause(); });
    navigator.mediaSession.setActionHandler('seekbackward', function () { a.currentTime = Math.max(0, a.currentTime - 15); });
    navigator.mediaSession.setActionHandler('seekforward', function () { a.currentTime = Math.min(a.duration || 1e9, a.currentTime + 15); });
  } catch (e) {}
})();
