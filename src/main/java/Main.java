
import javax.naming.Context;
import javax.naming.InitialContext;
import java.sql.Connection;
import java.sql.SQLException;
import java.util.Hashtable;

public class Main {

    public static void main(String[] args) {

        //String ip=args[0];
        //String port=args[1];

        Hashtable ht = new Hashtable();
        ht.put(Context.INITIAL_CONTEXT_FACTORY,
                "weblogic.jndi.WLInitialContextFactory");
        ht.put(Context.PROVIDER_URL,
                "t3://10.16.10.18:8000,10.16.10.18:8001");//+ip+":"+port);
        Connection conn = null;

        try {
           Context ctx = new InitialContext(ht);
            javax.sql.DataSource ds
                    = (javax.sql.DataSource) ctx.lookup ("jdbc/bovsecurityDS");
            conn = ds.getConnection();
			ctx.close();
        }
        catch (Exception e) {
            e.printStackTrace();
        }

        try {
            System.out.println(conn.isClosed());
            System.out.println(conn.getMetaData().getURL());
        } catch (SQLException e) {
            e.printStackTrace();
        }


    }
}
