package com.vn.ptpmud_backend.auth;

import jakarta.servlet.*;
import jakarta.servlet.http.*;

import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;

class ActiveSessionFilter extends OncePerRequestFilter {
    final SessionAuthenticationService sessions;

    ActiveSessionFilter(SessionAuthenticationService sessions) {
        this.sessions = sessions;
    }

    @Override
    protected void doFilterInternal(
            HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        var authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication instanceof JwtAuthenticationToken token
                && !sessions.active(token.getToken())) {
            SecurityContextHolder.clearContext();
            response.setStatus(401);
            response.setHeader("WWW-Authenticate", "Bearer");
            response.setContentType("application/problem+json");
            response.getWriter()
                    .write(
                            "{\"type\":\"about:blank\",\"status\":401,\"title\":\"Unauthorized\",\"detail\":\"Session"
                                + " has expired or was revoked.\"}");
            return;
        }
        chain.doFilter(request, response);
    }
}
