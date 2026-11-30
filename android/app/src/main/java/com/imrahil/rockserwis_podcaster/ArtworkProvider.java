package com.imrahil.rockserwis_podcaster;

import android.content.ContentProvider;
import android.content.ContentValues;
import android.database.Cursor;
import android.net.Uri;
import android.os.ParcelFileDescriptor;
import android.util.Log;

import java.io.File;
import java.io.FileNotFoundException;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.MalformedURLException;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;

/**
 * Serves podcast and episode artwork to Android Auto, which shows images in
 * its browse lists only from content:// URIs, not from https ones.
 *
 * <p>URIs have the form
 * {@code content://com.imrahil.rockserwis_podcaster.artwork/<encoded https URL>},
 * built by {@code MediaLibrary.contentArtworkUri} in Dart. Each image is
 * downloaded once into the cache directory and served from there.
 *
 * <p>The provider is exported so Android Auto can read it. It is read-only
 * and serves only https images from rockserwis.fm, so it can't be used to
 * fetch arbitrary URLs.
 */
public class ArtworkProvider extends ContentProvider {
    private static final String TAG = "ArtworkProvider";
    private static final String ALLOWED_HOST = "rockserwis.fm";
    private static final int TIMEOUT_MS = 15_000;
    private static final long MAX_BYTES = 10L * 1024 * 1024;

    @Override
    public boolean onCreate() {
        return true;
    }

    @Override
    public ParcelFileDescriptor openFile(Uri uri, String mode) throws FileNotFoundException {
        if (mode != null && !mode.equals("r")) {
            throw new FileNotFoundException("Artwork is read-only: " + uri);
        }
        URL url = artworkUrl(uri);
        File file = cacheFile(url);
        if (!file.exists()) {
            download(url, file);
        }
        return ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY);
    }

    @Override
    public String getType(Uri uri) {
        String path = uri.getLastPathSegment();
        if (path == null) return null;
        path = path.toLowerCase();
        if (path.endsWith(".png")) return "image/png";
        if (path.endsWith(".webp")) return "image/webp";
        if (path.endsWith(".gif")) return "image/gif";
        return "image/jpeg";
    }

    /** The https URL encoded in [uri], if it points to rockserwis.fm. */
    private static URL artworkUrl(Uri uri) throws FileNotFoundException {
        String encoded = uri.getLastPathSegment();
        if (encoded == null) {
            throw new FileNotFoundException("No artwork URL in " + uri);
        }
        try {
            // The URI carries the URL decoded: encode spaces again for HTTP.
            URL url = new URL(encoded.replace(" ", "%20"));
            if (!"https".equals(url.getProtocol()) || !ALLOWED_HOST.equals(url.getHost())) {
                throw new FileNotFoundException("Artwork not allowed: " + encoded);
            }
            return url;
        } catch (MalformedURLException e) {
            throw new FileNotFoundException("Invalid artwork URL: " + encoded);
        }
    }

    private File cacheFile(URL url) throws FileNotFoundException {
        File dir = new File(getContext().getCacheDir(), "artwork");
        if (!dir.isDirectory() && !dir.mkdirs()) {
            throw new FileNotFoundException("Can't create " + dir);
        }
        return new File(dir, sha1(url.toString()));
    }

    /** Downloads [url] to [file], via a temporary file so that concurrent
     *  requests never read a partly written image. */
    private static void download(URL url, File file) throws FileNotFoundException {
        File temp = null;
        HttpURLConnection connection = null;
        try {
            temp = File.createTempFile("download", ".tmp", file.getParentFile());
            connection = (HttpURLConnection) url.openConnection();
            connection.setConnectTimeout(TIMEOUT_MS);
            connection.setReadTimeout(TIMEOUT_MS);
            int status = connection.getResponseCode();
            if (status != HttpURLConnection.HTTP_OK) {
                throw new IOException("HTTP " + status);
            }
            long total = 0;
            try (InputStream in = connection.getInputStream();
                 OutputStream out = new FileOutputStream(temp)) {
                byte[] buffer = new byte[16 * 1024];
                int read;
                while ((read = in.read(buffer)) != -1) {
                    total += read;
                    if (total > MAX_BYTES) throw new IOException("Image too large");
                    out.write(buffer, 0, read);
                }
            }
            if (!temp.renameTo(file) && !file.exists()) {
                throw new IOException("Can't move the image to " + file);
            }
        } catch (IOException e) {
            Log.w(TAG, "Could not download " + url, e);
            throw new FileNotFoundException("Could not download " + url);
        } finally {
            if (connection != null) connection.disconnect();
            if (temp != null && temp.exists() && !temp.delete()) {
                Log.w(TAG, "Could not delete " + temp);
            }
        }
    }

    private static String sha1(String value) {
        try {
            byte[] hash = MessageDigest.getInstance("SHA-1")
                    .digest(value.getBytes(StandardCharsets.UTF_8));
            StringBuilder hex = new StringBuilder();
            for (byte b : hash) hex.append(String.format("%02x", b));
            return hex.toString();
        } catch (NoSuchAlgorithmException e) {
            // Every Android device supports SHA-1.
            throw new IllegalStateException(e);
        }
    }

    // Read-only: no queries or changes.

    @Override
    public Cursor query(Uri uri, String[] projection, String selection,
                        String[] selectionArgs, String sortOrder) {
        return null;
    }

    @Override
    public Uri insert(Uri uri, ContentValues values) {
        return null;
    }

    @Override
    public int delete(Uri uri, String selection, String[] selectionArgs) {
        return 0;
    }

    @Override
    public int update(Uri uri, ContentValues values, String selection, String[] selectionArgs) {
        return 0;
    }
}
