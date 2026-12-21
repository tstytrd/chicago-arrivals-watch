import java.nio.file.Files;
import java.nio.file.Path;
import java.security.KeyPair;
import java.security.KeyPairGenerator;

/**
 * Generates a Connect IQ developer signing key without openssl:
 * RSA 4096, private key written as PKCS#8 DER.
 *
 * Usage (Java 11+ can run a single source file directly):
 *   java tools/GenKey.java <output path, e.g. ~/.connectiq/developer_key.der>
 *
 * Keep the key OUTSIDE the repo and back it up: the Connect IQ store
 * only accepts updates signed with the same key.
 */
public class GenKey {
    public static void main(String[] args) throws Exception {
        if (args.length != 1) {
            System.err.println("usage: java GenKey.java <output.der>");
            System.exit(2);
        }
        Path out = Path.of(args[0]).toAbsolutePath();
        if (Files.exists(out)) {
            System.err.println("Refusing to overwrite existing key: " + out);
            System.exit(1);
        }
        if (out.getParent() != null) {
            Files.createDirectories(out.getParent());
        }
        KeyPairGenerator gen = KeyPairGenerator.getInstance("RSA");
        gen.initialize(4096);
        KeyPair pair = gen.generateKeyPair();
        byte[] der = pair.getPrivate().getEncoded(); // PKCS#8 DER
        if (!"PKCS#8".equals(pair.getPrivate().getFormat())) {
            throw new IllegalStateException("Unexpected key format: " + pair.getPrivate().getFormat());
        }
        Files.write(out, der);
        System.out.println("Wrote " + der.length + " bytes to " + out);
    }
}
