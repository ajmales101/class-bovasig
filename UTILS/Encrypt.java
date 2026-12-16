package UTILS;

import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;

public class Encrypt {
    private String password = null;

    public String getPassword() {
        return this.password;
    }

    public Encrypt() {
    }

    public String new2Password(String var1) {
        try {
            MessageDigest var2 = MessageDigest.getInstance("SHA-1");
            var2.update(var1.getBytes());
            byte[] var4 = var2.digest();
            return new String(var4);
        } catch (NoSuchAlgorithmException var5) {
            System.out.println("Rats, MD5 doesn't exist");
            System.out.println(var5.toString());
            return null;
        }
    }

    public void setPassword(String var1) {
        try {
            MessageDigest var2 = MessageDigest.getInstance("MD5");
            byte[] var3 = var1.getBytes();
            var2.update(var3);
            this.password = new String(var2.digest());
        } catch (NoSuchAlgorithmException var4) {
            System.out.println("Rats, MD5 doesn't exist");
            System.out.println(var4.toString());
        }

    }

    public static void main(String[] var0) {
        Encrypt var1 = new Encrypt();
        String var2 = "kaana";
        var1.setPassword(var2);
        System.out.println("Password: " + var2 + " ==> " + var1.getPassword() + "\new2Password:" + var1.new2Password(var2));
        var1.new2Password(var2);
    }
}
