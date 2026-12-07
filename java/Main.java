public class Main {
    public static void main(String[] args) {
        if (args.length != 3) {
            System.err.println("expected kernel, size, and mode");
            System.exit(2);
        }
        String kernel = args[0];
        String mode = args[2];
        if (!"sieve".equals(kernel) && !"matmul".equals(kernel)) {
            System.err.println("kernel must be sieve or matmul");
            System.exit(2);
        }
        if (!"check".equals(mode) && !"bench".equals(mode)) {
            System.err.println("mode must be check or bench");
            System.exit(2);
        }
        long size;
        try {
            size = Long.parseLong(args[1]);
        } catch (NumberFormatException ex) {
            System.err.println("size must be a base-10 integer");
            System.exit(2);
            return;
        }

        if ("sieve".equals(kernel)) {
            if ("bench".equals(mode)) {
                sieve(size);
                sieve(size);
                sieve(size);
                long started = System.nanoTime();
                long[] result = sieve(size);
                long elapsed = System.nanoTime() - started;
                System.out.println("count " + result[0]);
                System.out.println("sum " + result[1]);
                System.out.println("elapsed_ns " + elapsed);
            } else {
                long[] result = sieve(size);
                System.out.println("count " + result[0]);
                System.out.println("sum " + result[1]);
            }
        } else if ("bench".equals(mode)) {
            matmul(size);
            matmul(size);
            matmul(size);
            long started = System.nanoTime();
            double checksum = matmul(size);
            long elapsed = System.nanoTime() - started;
            System.out.println("checksum " + String.format("%.17g", checksum));
            System.out.println("elapsed_ns " + elapsed);
        } else {
            double checksum = matmul(size);
            System.out.println("checksum " + String.format("%.17g", checksum));
        }
    }

    private static long[] sieve(long limit) {
        long count = 0;
        long sum = 0;
        if (limit < 2) {
            return new long[] {count, sum};
        }
        byte[] mark = new byte[(int) limit];
        long i = 2;
        while (i < limit) {
            if (mark[(int) i] == 0) {
                count = count + 1;
                sum = sum + i;
                long p = i * i;
                if (p < limit) {
                    long j = p;
                    while (j < limit) {
                        mark[(int) j] = 1;
                        j = j + i;
                    }
                }
            }
            i = i + 1;
        }
        return new long[] {count, sum};
    }

    private static double matmul(long n) {
        long mod = 2147483648L;
        long state = 1;
        long cells = n * n;
        double[] a = new double[(int) cells];
        double[] b = new double[(int) cells];
        for (long t = 0; t < cells; t++) {
            state = (1103515245L * state + 12345L) % mod;
            a[(int) t] = ((double) (state % 1000L)) / 10.0;
        }
        for (long t = 0; t < cells; t++) {
            state = (1103515245L * state + 12345L) % mod;
            b[(int) t] = ((double) (state % 1000L)) / 10.0;
        }
        double checksum = 0.0;
        for (long i = 0; i < n; i++) {
            for (long j = 0; j < n; j++) {
                double acc = 0.0;
                for (long k = 0; k < n; k++) {
                    acc = acc + a[(int) (i * n + k)] * b[(int) (k * n + j)];
                }
                checksum = checksum + acc;
            }
        }
        return checksum;
    }
}
