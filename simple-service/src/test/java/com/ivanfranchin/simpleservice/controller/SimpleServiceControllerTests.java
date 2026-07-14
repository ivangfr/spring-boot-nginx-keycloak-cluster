package com.ivanfranchin.simpleservice.controller;

import com.ivanfranchin.simpleservice.security.JwtAuthenticationTokenConverter;
import com.ivanfranchin.simpleservice.security.SecurityConfig;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(SimpleServiceController.class)
@Import(SecurityConfig.class)
class SimpleServiceControllerTests {

    @MockitoBean
    private JwtDecoder jwtDecoder;

    @MockitoBean
    private JwtAuthenticationTokenConverter jwtAuthenticationTokenConverter;

    @Autowired
    private MockMvc mockMvc;

    @Test
    void shouldReturnPublicString() throws Exception {
        mockMvc.perform(get("/public"))
                .andExpect(status().isOk())
                .andExpect(content().string("Hi World, I am a public endpoint"));
    }

    @Test
    void publicEndpointShouldBeAccessibleWithoutAuthentication() throws Exception {
        mockMvc.perform(get("/public")).andExpect(status().isOk());
    }

    @Test
    void shouldReturnSecuredStringWithJwt() throws Exception {
        mockMvc.perform(get("/secured").with(jwt())).andExpect(status().isForbidden());
    }

    @Test
    void securedEndpointShouldRequireAuthentication() throws Exception {
        mockMvc.perform(get("/secured")).andExpect(status().isUnauthorized());
    }

    @Test
    void securedEndpointShouldBeAccessibleWithJwt() throws Exception {
        mockMvc.perform(get("/secured").with(jwt())).andExpect(status().isForbidden());
    }
}
