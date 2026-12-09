// CloudFront Function (cloudfront-js-2.0), viewer request, mode "spa".
//
// A path whose last segment has no file extension is a client-side route:
// serve /index.html for it so a reload or a deep link works. Paths with an
// extension (/assets/app.3f9c.js, /favicon.ico) go to S3 as they are, so a
// missing asset is a real 404, not index.html with status 200.
//
// /.well-known/ is left alone: those paths are read by machines that
// expect the file or a 404, never an HTML page.
function handler(event) {
  var request = event.request;
  var uri = request.uri;

  if (uri.indexOf('/.well-known/') === 0) {
    return request;
  }

  var last = uri.substring(uri.lastIndexOf('/') + 1);
  if (last.indexOf('.') === -1) {
    request.uri = '/index.html';
  }

  return request;
}
