import('./app.js').catch((error) => {
  console.error(error);
  document.querySelector('#say').innerHTML =
    '<h1>The journal could not be loaded</h1><p>Serve this folder over HTTP, then reload the page.</p>';
});
