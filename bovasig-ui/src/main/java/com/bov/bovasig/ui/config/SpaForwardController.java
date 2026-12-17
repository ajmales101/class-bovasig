package com.bov.bovasig.ui.config;

import org.springframework.stereotype.Controller;
import org.springframework.web.bind.annotation.RequestMapping;

/**
 * Forwards React client-side routes to index.html when packaged as a single JAR.
 */
@Controller
public class SpaForwardController {

    @RequestMapping(value = {"/db-jobs", "/java-jobs", "/scheduled-jobs", "/parameters", "/login"})
    public String forward() {
        return "forward:/index.html";
    }
}
